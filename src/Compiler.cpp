#include "noria/Compiler.hpp"

#include "noria/Codegen.hpp"
#include "noria/CompilerCache.hpp"
#include "noria/Diagnostic.hpp"
#include "noria/Lexer.hpp"
#include "noria/ModuleResolver.hpp"
#include "noria/Monomorphize.hpp"
#include "noria/Parser.hpp"
#include "noria/TypeChecker.hpp"

#include <algorithm>
#include <chrono>
#include <filesystem>

namespace noria {

  namespace {

    void validateMainEntryPoint(const ast::Module& module, SourceLocation endOfFile) {
      const auto main =
          std::find_if(module.functions.begin(), module.functions.end(),
                       [](const ast::Function& function) { return function.name == "main"; });
      if (main == module.functions.end()) {
        throw CompileError(formatDiagnostic(endOfFile, DiagnosticStage::TypeCheck,
                                            "missing entry point; expected 'fn main() -> i32'"));
      }

      if (!main->typeParams.empty() || main->implTag.has_value()) {
        throw CompileError(formatDiagnostic(
            main->location, DiagnosticStage::TypeCheck,
            "entry point 'main' must not be generic; expected 'fn main() -> i32'"));
      }
      // `fn main(args: [str]) -> i32` receives the command line; see ModuleEmitter.
      const bool takesArguments = main->parameters.size() == 1 &&
                                  main->parameters.front().type == Type::array(Type::str());
      if (!main->parameters.empty() && !takesArguments) {
        throw CompileError(formatDiagnostic(
            main->location, DiagnosticStage::TypeCheck,
            "entry point 'main' must take no parameters or a single '[str]' parameter; expected "
            "'fn main() -> i32' or 'fn main(args: [str]) -> i32'"));
      }
      if (!main->returnType || *main->returnType != Type::i32()) {
        throw CompileError(
            formatDiagnostic(main->location, DiagnosticStage::TypeCheck,
                             "entry point 'main' must return i32, got " +
                                 (main->returnType ? main->returnType->name()
                                                   : std::string{"<inferred>"})));
      }
    }

    // Records the time since the previous lap under a phase name; a no-op without a sink.
    class PhaseTimer {
    public:
      explicit PhaseTimer(PhaseTimings* sink)
          : sink_(sink), last_(std::chrono::steady_clock::now()) {}

      void lap(const char* phase) {
        if (sink_ == nullptr) {
          return;
        }
        const auto now = std::chrono::steady_clock::now();
        sink_->phases.push_back({phase, std::chrono::duration<double>(now - last_).count()});
        last_ = now;
      }

    private:
      PhaseTimings* sink_;
      std::chrono::steady_clock::time_point last_;
    };

    CompilerCache* compilerCacheFor(const CompileOptions& options) {
      return options.useProcessCache ? &processCompilerCache() : nullptr;
    }

    PipelineOutput compileParsedModule(std::vector<Token> tokens, ast::Module module,
                                       StopAfter stopAfter, const CompileOptions& options,
                                       PhaseTimer& timer, SymbolOrigins symbolOrigins = {}) {
      PipelineOutput output;
      applyDefaultAdtImplementations(module, symbolOrigins);
      output.tokens = std::move(tokens);
      output.module = std::move(module);

      if (stopAfter == StopAfter::Ast) {
        return output;
      }

      TypeChecker checker;
      checker.check(output.module, symbolOrigins);
      validateMainEntryPoint(output.module, output.tokens.back().location);
      timer.lap("typecheck");

      const MonomorphizationResult monomorphization =
          monomorphizeGenerics(output.module, checker, symbolOrigins, compilerCacheFor(options),
                               options.frontierOnlySpecialization);
      timer.lap("monomorphize");

      if (stopAfter == StopAfter::Typed) {
        return output;
      }

      LLVMGenerator generator;
      generator.setFunctionSpecializationTypeArgs(monomorphization.functionSpecializationTypeArgs);
      generator.setStructSpecializationTypeArgs(monomorphization.structSpecializationTypeArgs);
      output.LLVM = generator.generate(output.module);
      timer.lap("ir");
      return output;
    }

  } // namespace

  PipelineOutput compileSource(std::string_view source, StopAfter stopAfter,
                               const CompileOptions& options) {

    PhaseTimer timer(options.phaseTimings);
    Lexer lexer(source, options.rootFileName);
    std::vector<Token> tokens = lexer.lex();
    timer.lap("lex");
    if (stopAfter == StopAfter::Tokens) {
      PipelineOutput output;
      output.tokens = std::move(tokens);
      return output;
    }

    Parser parser(tokens);
    ast::Module rootModule = parser.parseModule();
    timer.lap("parse");

    if (rootModule.imports.empty()) {
      return compileParsedModule(std::move(tokens), std::move(rootModule), stopAfter, options,
                                 timer);
    }

    if (!options.stdlibRoot.has_value()) {
      throw CompileError("imports require compileSource with CompileOptions");
    }
    if (!std::filesystem::is_directory(*options.stdlibRoot)) {
      throw CompileError("stdlib root does not exist: " + options.stdlibRoot->string());
    }

    FileModuleSourceProvider provider(*options.stdlibRoot);
    ResolvedProgram resolved =
        resolveImports(std::move(rootModule), options, provider, compilerCacheFor(options));
    timer.lap("imports");
    return compileParsedModule(std::move(tokens), std::move(resolved.module), stopAfter, options,
                               timer, resolved.symbolOrigins);
  }

} // namespace noria
