#include "noria/AstPrinter.hpp"
#include "noria/Compiler.hpp"
#include "noria/Diagnostic.hpp"
#include "noria/Runtime.hpp"
#include "noria/Token.hpp"

#include <cerrno>
#include <chrono>
#include <cstdlib>
#include <cstring>
#include <exception>
#include <filesystem>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <optional>
#include <sstream>
#include <stddef.h>
#include <stdint.h>
#include <string>
#include <string_view>
#include <system_error>
#include <vector>

#if defined(_WIN32)
#define NOMINMAX
#define WIN32_LEAN_AND_MEAN
#include <fcntl.h>
#include <io.h>
#include <random>
#include <windows.h>
#else
#include <spawn.h>
#include <sys/wait.h>
#include <unistd.h>

extern char** environ;
#endif

#if defined(__APPLE__)
#include <mach-o/dyld.h>
#endif

namespace {

  enum class OutputMode {
    LlvmIr,
    Tokens,
    Ast,
    NativeExecutable,
  };

  struct Options {
    std::filesystem::path inputPath;
    std::filesystem::path outputPath;
    std::filesystem::path stdlibRoot;
    OutputMode outputMode = OutputMode::LlvmIr;
    uint32_t optimizationLevel = 0;
    bool timePhases = false;
  };

  // Times driver-side phases (opt, llc, link) into the same list as compileSource's phases.
  class DriverTimer {
  public:
    explicit DriverTimer(noria::PhaseTimings* sink) : sink_(sink) {}

    template <typename Fn> void time(const std::string& phase, Fn&& fn) {
      if (sink_ == nullptr) {
        fn();
        return;
      }
      const auto start = std::chrono::steady_clock::now();
      fn();
      sink_->phases.push_back(
          {phase, std::chrono::duration<double>(std::chrono::steady_clock::now() - start).count()});
    }

  private:
    noria::PhaseTimings* sink_;
  };

  const char* displayName(const char* argv0) {
    if (argv0 == nullptr || argv0[0] == '\0') {
      return "noria";
    }
    return argv0;
  }

  void printUsage(const char* argv0, std::ostream& out) {
    const char* name = displayName(argv0);
    out << "Noria compiler\n\n";
    out << "Usage:\n";
    out << "  " << name
        << " [--emit-tokens|--emit-ast] [--stdlib <dir>] [-O0|-O1|-O2|-O3] [--time-phases] "
           "<input.noria> [-o output]\n";
    out << "  " << name
        << " build [--stdlib <dir>] [-O0|-O1|-O2|-O3] [--time-phases] <input.noria> [-o "
           "executable]\n\n";
    out << "Examples:\n";
    out << "  " << name << " examples/basic/return_answer.noria\n";
    out << "  " << name << " examples/basic/return_answer.noria -o build/return_answer.ll\n\n";
    out << "  " << name << " --emit-tokens examples/basic/lexer_smoke.noria\n";
    out << "  " << name << " --emit-ast examples/basic/factorial.noria\n\n";
    out << "  " << name << " build examples/basic/factorial.noria -o build/factorial\n\n";
    out << "  " << name << " -O2 examples/basic/variables.noria -o build/variables.opt.ll\n\n";
    out << "  " << name << " build --time-phases -O2 examples/basic/factorial.noria -o build/f\n\n";
    out << "--time-phases prints the wall time of each compiler phase to stderr.\n\n";
    out << "Current output:\n";
    out << "  LLVM IR text by default, or debug output with --emit-tokens / --emit-ast\n";
  }

  void appendUnique(std::vector<std::filesystem::path>& paths, std::filesystem::path candidate) {
    std::error_code error;
    const auto absolute = std::filesystem::absolute(candidate, error);
    if (!error) {
      candidate = absolute.lexically_normal();
    }
    for (const auto& existing : paths) {
      if (existing == candidate) {
        return;
      }
    }
    paths.push_back(std::move(candidate));
  }

  std::optional<std::filesystem::path> platformExecutablePath() {
#if defined(__APPLE__)
    uint32_t size = 1024;
    std::vector<char> buffer(size);
    if (_NSGetExecutablePath(buffer.data(), &size) != 0) {
      if (size == 0) {
        return std::nullopt;
      }
      buffer.resize(size);
      if (_NSGetExecutablePath(buffer.data(), &size) != 0) {
        return std::nullopt;
      }
    }
    return std::filesystem::path(buffer.data());
#elif defined(__linux__)
    std::error_code error;
    std::filesystem::path path = std::filesystem::read_symlink("/proc/self/exe", error);
    if (error) {
      return std::nullopt;
    }
    if (path.is_absolute()) {
      return path;
    }
    return std::filesystem::path("/proc/self") / path;
#elif defined(_WIN32)
    std::vector<wchar_t> buffer(MAX_PATH);
    while (true) {
      const DWORD length =
          GetModuleFileNameW(nullptr, buffer.data(), static_cast<DWORD>(buffer.size()));
      if (length == 0) {
        return std::nullopt;
      }
      // A full buffer means the path was truncated.
      if (length < buffer.size()) {
        return std::filesystem::path(std::wstring(buffer.data(), length));
      }
      buffer.resize(buffer.size() * 2);
    }
#else
    return std::nullopt;
#endif
  }

#if defined(_WIN32)
  constexpr char pathListSeparator = ';';
#else
  constexpr char pathListSeparator = ':';
#endif

  void collectArgv0Directories(std::vector<std::filesystem::path>& directories, const char* argv0) {
    if (argv0 == nullptr || argv0[0] == '\0') {
      return;
    }

    const std::filesystem::path given(argv0);
    if (given != given.filename()) {
      appendUnique(directories, given.parent_path());
      std::error_code error;
      const auto canonical = std::filesystem::canonical(given, error);
      if (!error) {
        appendUnique(directories, canonical.parent_path());
      }
      return;
    }

    const char* pathEnv = std::getenv("PATH");
    if (pathEnv == nullptr) {
      return;
    }

    std::string_view remaining(pathEnv);
    while (true) {
      const auto separator = remaining.find(pathListSeparator);
      const std::string_view dirView =
          separator == std::string_view::npos ? remaining : remaining.substr(0, separator);
      const std::filesystem::path dir = dirView.empty()
                                            ? std::filesystem::path(".")
                                            : std::filesystem::path(std::string(dirView));
      std::filesystem::path candidate = dir / given;
#if defined(_WIN32)
      // Windows finds `noria` on PATH as noria.exe.
      if (!given.has_extension()) {
        candidate += ".exe";
      }
#endif
      std::error_code error;
      if (std::filesystem::exists(candidate, error) && !error) {
        appendUnique(directories, dir);
        const auto canonical = std::filesystem::canonical(candidate, error);
        if (!error) {
          appendUnique(directories, canonical.parent_path());
        }
        return;
      }
      if (separator == std::string_view::npos) {
        return;
      }
      remaining.remove_prefix(separator + 1);
    }
  }

  std::vector<std::filesystem::path> compilerDirectories(const char* argv0) {
    std::vector<std::filesystem::path> directories;
    if (const auto platform = platformExecutablePath()) {
      appendUnique(directories, platform->parent_path());
      std::error_code error;
      const auto canonical = std::filesystem::canonical(*platform, error);
      if (!error) {
        appendUnique(directories, canonical.parent_path());
      }
    }
    collectArgv0Directories(directories, argv0);
    return directories;
  }

  std::filesystem::path defaultStdlibRoot(const char* argv0) {
    if (const char* env = std::getenv("NORIA_STDLIB"); env != nullptr && env[0] != '\0') {
      return env;
    }

    const std::vector<std::filesystem::path> directories = compilerDirectories(argv0);
    if (directories.empty()) {
      throw noria::CompileError(
          "failed to locate the noria executable; pass --stdlib <dir> or set NORIA_STDLIB");
    }

    for (const auto& exeDir : directories) {
      const std::filesystem::path candidates[] = {
          exeDir / "stdlib",
          exeDir.parent_path() / "stdlib",
          exeDir.parent_path() / "share" / "noria" / "stdlib",
      };
      for (const auto& candidate : candidates) {
        std::error_code error;
        if (!std::filesystem::is_directory(candidate, error) || error) {
          continue;
        }
        const auto canonical = std::filesystem::canonical(candidate, error);
        if (!error) {
          return canonical;
        }
        return candidate;
      }
    }

    return directories.front().parent_path() / "stdlib";
  }

  bool parseOptionToken(Options& options, int& index, int argc, char** argv) {
    const std::string arg = argv[index];
    if (arg == "build") {
      options.outputMode = OutputMode::NativeExecutable;
      return true;
    }

    if (arg == "--stdlib") {
      if (index + 1 >= argc) {
        throw noria::CompileError("expected directory after --stdlib");
      }
      options.stdlibRoot = argv[++index];
      return true;
    }

    if (arg == "-O0" || arg == "-O1" || arg == "-O2" || arg == "-O3") {
      options.optimizationLevel = static_cast<uint32_t>(arg[2] - '0');
      return true;
    }

    if (arg == "-o") {
      if (index + 1 >= argc) {
        throw noria::CompileError("expected path after -o");
      }
      options.outputPath = argv[++index];
      return true;
    }

    if (arg == "--time-phases") {
      options.timePhases = true;
      return true;
    }

    if (arg == "--emit-tokens") {
      options.outputMode = OutputMode::Tokens;
      return true;
    }

    if (arg == "--emit-ast") {
      options.outputMode = OutputMode::Ast;
      return true;
    }

    if (arg == "-h" || arg == "--help") {
      printUsage(argv[0], std::cout);
      std::exit(0);
    }

    return false;
  }

  Options parseOptions(int argc, char** argv) {
    Options options;

    for (int index{1}; index < argc; ++index) {
      if (parseOptionToken(options, index, argc, argv)) {
        continue;
      }

      if (!options.inputPath.empty()) {
        throw noria::CompileError("only one input file is supported");
      }
      options.inputPath = argv[index];
    }

    if (options.inputPath.empty()) {
      printUsage(displayName(argv[0]), std::cerr);
      throw noria::CompileError("missing input file");
    }

    if (options.stdlibRoot.empty()) {
      options.stdlibRoot = defaultStdlibRoot(argv[0]);
    }

    return options;
  }

  std::string readFile(const std::filesystem::path& path) {
    std::ifstream file(path);
    if (!file) {
      throw noria::CompileError("failed to open input file: " + path.string());
    }

    std::ostringstream buffer;
    buffer << file.rdbuf();
    return buffer.str();
  }

  void writeOutput(const std::filesystem::path& path, const std::string& text) {
    if (path.empty()) {
      std::cout << text;
      return;
    }

    // Binary mode: emitted IR, tokens and ASTs are LF text on every host.
    std::ofstream file(path, std::ios::binary);
    if (!file) {
      throw noria::CompileError("failed to open output file: " + path.string());
    }
    file << text;
  }

  std::string joinCommand(const std::vector<std::string>& args) {
    std::ostringstream out;
    for (std::size_t index = 0; index < args.size(); ++index) {
      if (index != 0) {
        out << ' ';
      }
      out << args[index];
    }
    return out.str();
  }

#if defined(_WIN32)
  std::string windowsErrorMessage(DWORD code) {
    char buffer[512];
    const DWORD length = FormatMessageA(FORMAT_MESSAGE_FROM_SYSTEM | FORMAT_MESSAGE_IGNORE_INSERTS,
                                        nullptr, code, 0, buffer, sizeof(buffer), nullptr);
    std::string message(buffer, length);
    while (!message.empty() &&
           (message.back() == '\n' || message.back() == '\r' || message.back() == '.')) {
      message.pop_back();
    }
    return message.empty() ? "error " + std::to_string(code) : message;
  }

  // Quotes one argument so the child's C runtime splits the command line back into
  // exactly this argument (the CommandLineToArgvW rules).
  std::wstring quoteWindowsArgument(const std::string& arg) {
    const std::wstring wide = std::filesystem::path(arg).wstring();
    if (!wide.empty() && wide.find_first_of(L" \t\n\v\"") == std::wstring::npos) {
      return wide;
    }

    std::wstring quoted = L"\"";
    size_t backslashes = 0;
    for (const wchar_t character : wide) {
      if (character == L'\\') {
        ++backslashes;
        continue;
      }
      if (character == L'"') {
        quoted.append(backslashes * 2 + 1, L'\\');
      } else {
        quoted.append(backslashes, L'\\');
      }
      quoted.push_back(character);
      backslashes = 0;
    }
    quoted.append(backslashes * 2, L'\\');
    quoted.push_back(L'"');
    return quoted;
  }

  // Finds the program the way posix_spawnp does: a name with a directory is used as given, and a
  // bare name is looked up on PATH only. Left to search for itself, CreateProcessW would look in
  // the compiler's folder and the current directory first, so a stray clang.exe there would run.
  std::wstring windowsProgramPath(const std::string& program) {
    std::filesystem::path path(program);
    if (!path.has_extension()) {
      path += L".exe";
    }
    if (path.has_parent_path()) {
      return path.wstring();
    }

    const DWORD searchPathSize = GetEnvironmentVariableW(L"PATH", nullptr, 0);
    if (searchPathSize == 0) {
      throw noria::CompileError("failed to launch " + program + ": PATH is not set");
    }
    std::wstring searchPath(searchPathSize, L'\0');
    searchPath.resize(GetEnvironmentVariableW(L"PATH", searchPath.data(), searchPathSize));

    const std::wstring name = path.wstring();
    std::wstring found(MAX_PATH, L'\0');
    while (true) {
      const DWORD length = SearchPathW(searchPath.c_str(), name.c_str(), nullptr,
                                       static_cast<DWORD>(found.size()), found.data(), nullptr);
      if (length == 0) {
        throw noria::CompileError("failed to launch " + program + ": " +
                                  windowsErrorMessage(GetLastError()));
      }
      // A length past the buffer is the size needed, counting the terminating null.
      if (length < found.size()) {
        found.resize(length);
        return found;
      }
      found.resize(length);
    }
  }

  void runCommand(const std::vector<std::string>& args) {
    if (args.empty()) {
      throw noria::CompileError("internal error: empty command");
    }

    const std::wstring program = windowsProgramPath(args.front());
    std::wstring commandLine;
    for (const auto& arg : args) {
      if (!commandLine.empty()) {
        commandLine.push_back(L' ');
      }
      commandLine += quoteWindowsArgument(arg);
    }

    STARTUPINFOW startup{};
    startup.cb = sizeof(startup);
    PROCESS_INFORMATION process{};
    // Inheriting handles lets the tool write to the same stdout and stderr as the compiler.
    if (!CreateProcessW(program.c_str(), commandLine.data(), nullptr, nullptr, TRUE, 0, nullptr,
                        nullptr, &startup, &process)) {
      throw noria::CompileError("failed to launch " + args.front() + ": " +
                                windowsErrorMessage(GetLastError()));
    }
    CloseHandle(process.hThread);

    DWORD exitCode = 0;
    const bool waited = WaitForSingleObject(process.hProcess, INFINITE) == WAIT_OBJECT_0 &&
                        GetExitCodeProcess(process.hProcess, &exitCode);
    const DWORD waitError = waited ? 0 : GetLastError();
    CloseHandle(process.hProcess);
    if (!waited) {
      throw noria::CompileError("failed to wait for " + args.front() + ": " +
                                windowsErrorMessage(waitError));
    }

    if (exitCode != 0) {
      throw noria::CompileError("command failed (" + std::to_string(exitCode) +
                                "): " + joinCommand(args));
    }
  }
#else
  void runCommand(const std::vector<std::string>& args) {
    if (args.empty()) {
      throw noria::CompileError("internal error: empty command");
    }

    std::vector<char*> argv;
    argv.reserve(args.size() + 1);
    for (const auto& arg : args) {
      argv.push_back(const_cast<char*>(arg.c_str()));
    }
    argv.push_back(nullptr);

    pid_t pid = 0;
    const int spawned =
        posix_spawnp(&pid, args.front().c_str(), nullptr, nullptr, argv.data(), environ);
    if (spawned != 0) {
      throw noria::CompileError("failed to launch " + args.front() + ": " + std::strerror(spawned));
    }

    int status = 0;
    pid_t waited = -1;
    do {
      waited = waitpid(pid, &status, 0);
    } while (waited < 0 && errno == EINTR);
    if (waited < 0) {
      throw noria::CompileError("failed to wait for " + args.front() + ": " + std::strerror(errno));
    }

    if (WIFEXITED(status)) {
      const int exitCode = WEXITSTATUS(status);
      if (exitCode != 0) {
        throw noria::CompileError("command failed (" + std::to_string(exitCode) +
                                  "): " + joinCommand(args));
      }
      return;
    }

    if (WIFSIGNALED(status)) {
      throw noria::CompileError("command terminated by signal " + std::to_string(WTERMSIG(status)) +
                                ": " + joinCommand(args));
    }

    throw noria::CompileError("command failed: " + joinCommand(args));
  }
#endif

  bool pathExists(const std::filesystem::path& path) {
    std::error_code error;
    return std::filesystem::exists(path, error) && !error;
  }

  std::string llvmToolPath(std::string_view toolName) {
    const char* llvmBinEnv = std::getenv("LLVM_BIN");
    if (llvmBinEnv != nullptr) {
#if defined(_WIN32)
      // The file is llc.exe: without the suffix the existence check before llc fails.
      return std::string(llvmBinEnv) + "/" + std::string(toolName) + ".exe";
#else
      return std::string(llvmBinEnv) + "/" + std::string(toolName);
#endif
    }

    const std::filesystem::path currentHomebrewPath =
        std::filesystem::path("/opt/homebrew/opt/llvm/bin") / std::string(toolName);
    if (pathExists(currentHomebrewPath)) {
      return currentHomebrewPath.string();
    }

    const std::filesystem::path versionedHomebrewPath =
        std::filesystem::path("/opt/homebrew/opt/llvm@15/bin") / std::string(toolName);
    if (pathExists(versionedHomebrewPath)) {
      return versionedHomebrewPath.string();
    }

    return std::string(toolName);
  }

  // Homebrew LLVM's clang cannot link macOS host binaries (SDK / libSystem).
  // Native builds use the system driver; llvmToolPath stays for `opt` and `llc`.
  std::string hostClangPath() {
    const std::filesystem::path systemClang{"/usr/bin/clang"};
    if (pathExists(systemClang)) {
      return systemClang.string();
    }
    return "clang";
  }

  std::filesystem::path createUniqueTempDirectory() {
    std::error_code error;
    const auto tmpRoot = std::filesystem::temp_directory_path(error);
    if (error) {
      throw noria::CompileError("failed to resolve temporary directory: " + error.message());
    }

#if defined(_WIN32)
    // MinGW has no mkdtemp: pick a random name and let create_directory report collisions.
    std::random_device random;
    for (uint32_t attempt = 0; attempt < 100; ++attempt) {
      std::ostringstream name;
      name << "noria-" << std::hex << static_cast<uint32_t>(random());
      const std::filesystem::path candidate = tmpRoot / name.str();
      if (std::filesystem::create_directory(candidate, error)) {
        return candidate;
      }
      if (error) {
        throw noria::CompileError("failed to create temporary directory: " + error.message());
      }
    }
    throw noria::CompileError("failed to create temporary directory: every name tried exists");
#else
    std::string tmpl = (tmpRoot / "noria-XXXXXX").string();
    if (mkdtemp(tmpl.data()) == nullptr) {
      throw noria::CompileError(std::string("failed to create temporary directory: ") +
                                std::strerror(errno));
    }
    return tmpl;
#endif
  }

  struct ScopedTempDirectory {
    std::filesystem::path path;

    ScopedTempDirectory() : path(createUniqueTempDirectory()) {}
    ScopedTempDirectory(const ScopedTempDirectory&) = delete;
    ScopedTempDirectory& operator=(const ScopedTempDirectory&) = delete;

    ~ScopedTempDirectory() {
      std::error_code error;
      std::filesystem::remove_all(path, error);
    }
  };

  std::string optimizeLlvmIr(const std::string& llvmIr, uint32_t optimizationLevel) {
    if (optimizationLevel == 0) {
      return llvmIr;
    }

    const ScopedTempDirectory temp;
    const std::filesystem::path inputPath = temp.path / "input.ll";
    const std::filesystem::path outputPath = temp.path / "output.ll";

    writeOutput(inputPath, llvmIr);
    runCommand({llvmToolPath("opt"), "-O" + std::to_string(optimizationLevel), "-S",
                inputPath.string(), "-o", outputPath.string()});
    return readFile(outputPath);
  }

  void buildNativeExecutable(const std::filesystem::path& outputPath, const std::string& llvmIr,
                             DriverTimer& timer) {
#if defined(_WIN32)
    constexpr std::string_view defaultExecutable = "a.exe";
#else
    constexpr std::string_view defaultExecutable = "a.out";
#endif
    const std::filesystem::path executable =
        outputPath.empty() ? std::filesystem::path(defaultExecutable) : outputPath;
    const ScopedTempDirectory temp;
    const std::filesystem::path llPath = temp.path / "program.ll";
    const std::filesystem::path objPath = temp.path / "program.o";
    const std::string targetTriple = noria::runtime::targetTriple();
    const std::string llcPath = llvmToolPath("llc");

    writeOutput(llPath, llvmIr);

    // Homebrew `opt` can emit IR Apple clang cannot parse (e.g. target_memN memory
    // attributes). Assemble with the same LLVM's llc, then link with the host driver.
    std::string linkInput = llPath.string();
    if (pathExists(llcPath)) {
      timer.time("llc", [&] {
        runCommand({llcPath, "-relocation-model=pic", "-filetype=obj", llPath.string(), "-o",
                    objPath.string()});
      });
      linkInput = objPath.string();
    }

    std::vector<std::string> command{hostClangPath()};
    if (!targetTriple.empty()) {
      command.push_back("--target=" + targetTriple);
    }
    // Linux needs libm for llvm.sqrt.f64 / llvm.pow.f64; macOS provides them via libSystem.
    command.push_back(linkInput);
    command.push_back("-lm");
    command.push_back("-o");
    command.push_back(executable.string());
    timer.time("link", [&] { runCommand(command); });
  }

  std::string escapeTokenText(const std::string& text) {
    std::string escaped;
    for (const char character : text) {
      switch (character) {
      case '\n':
        escaped += "\\n";
        break;
      case '\r':
        escaped += "\\r";
        break;
      case '\t':
        escaped += "\\t";
        break;
      case '"':
        escaped += "\\\"";
        break;
      case '\\':
        escaped += "\\\\";
        break;
      default:
        escaped += character;
        break;
      }
    }
    return escaped;
  }

  std::string dumpTokens(const std::vector<noria::Token>& tokens) {
    std::ostringstream out;

    for (const auto& token : tokens) {
      out << tokenKindName(token.kind) << " \"" << escapeTokenText(token.text) << "\" "
          << token.location.line << ":" << token.location.column << "\n";
    }

    return out.str();
  }

  noria::StopAfter stopAfterForOutputMode(OutputMode outputMode) {
    switch (outputMode) {
    case OutputMode::Tokens:
      return noria::StopAfter::Tokens;
    case OutputMode::Ast:
      return noria::StopAfter::Ast;
    case OutputMode::LlvmIr:
    case OutputMode::NativeExecutable:
      return noria::StopAfter::Ir;
    }

    return noria::StopAfter::Ir;
  }

  noria::CompileOptions compileOptionsFor(const Options& options) {
    noria::CompileOptions compileOptions;
    compileOptions.stdlibRoot = options.stdlibRoot;
    compileOptions.rootFileName = options.inputPath.string();
    return compileOptions;
  }

  void writePipelineOutput(const Options& options, const noria::PipelineOutput& output,
                           noria::PhaseTimings* timings) {
    DriverTimer timer(timings);
    if (options.outputMode == OutputMode::Tokens) {
      writeOutput(options.outputPath, dumpTokens(output.tokens));
      return;
    }

    if (options.outputMode == OutputMode::Ast) {
      std::ostringstream out;
      noria::printAst(output.module, out);
      writeOutput(options.outputPath, out.str());
      return;
    }

    std::string llvmIr;
    if (options.optimizationLevel == 0) {
      llvmIr = output.LLVM;  // -O0 skips opt entirely, so there is no phase to time
    } else {
      timer.time("opt -O" + std::to_string(options.optimizationLevel),
                 [&] { llvmIr = optimizeLlvmIr(output.LLVM, options.optimizationLevel); });
    }
    if (options.outputMode == OutputMode::NativeExecutable) {
      buildNativeExecutable(options.outputPath, llvmIr, timer);
      return;
    }

    writeOutput(options.outputPath, llvmIr);
  }

  void printPhaseTimings(const Options& options, const noria::PhaseTimings& timings) {
    double total = 0.0;
    std::cerr << "noria: phase times for " << options.inputPath.string() << "\n";
    std::cerr << std::fixed << std::setprecision(3);
    for (const noria::PhaseTiming& timing : timings.phases) {
      std::cerr << "  " << std::left << std::setw(14) << timing.phase << std::right
                << std::setw(10) << timing.seconds * 1000.0 << " ms\n";
      total += timing.seconds;
    }
    std::cerr << "  " << std::left << std::setw(14) << "total" << std::right << std::setw(10)
              << total * 1000.0 << " ms\n";
  }

  void runCompiler(int argc, char** argv) {
    const Options options = parseOptions(argc, argv);
    const std::string source = readFile(options.inputPath);
    noria::PhaseTimings timings;
    noria::CompileOptions compileOptions = compileOptionsFor(options);
    if (options.timePhases) {
      compileOptions.phaseTimings = &timings;
    }
    const noria::PipelineOutput output =
        noria::compileSource(source, stopAfterForOutputMode(options.outputMode), compileOptions);
    writePipelineOutput(options, output, options.timePhases ? &timings : nullptr);
    if (options.timePhases) {
      printPhaseTimings(options, timings);
    }
  }

} // namespace

int main(int argc, char** argv) {
#if defined(_WIN32)
  // IR, tokens and ASTs written to stdout stay LF, as they are when written to a file. A process
  // started without a stdout gets descriptor -2, and _setmode on it would call the C runtime's
  // invalid-parameter handler, which by default ends the process.
  if (const int32_t stdoutDescriptor = _fileno(stdout); stdoutDescriptor >= 0) {
    _setmode(stdoutDescriptor, _O_BINARY);
  }
#endif
  try {
    runCompiler(argc, argv);
  } catch (const noria::CompileError& error) {
    std::cerr << "noria: error: " << error.what() << "\n";
    return 1;
  } catch (const std::exception& error) {
    std::cerr << "noria: error: " << error.what() << "\n";
    return 1;
  }

  return 0;
}
