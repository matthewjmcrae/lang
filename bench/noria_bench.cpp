// Compiler front-end benchmark for docs/PERFORMANCE.md.
//
// Times noria::compileSource(source, StopAfter::Ir) in-process: lexing, parsing, import
// resolution, type checking, monomorphization, and LLVM IR text generation. It does not run the
// LLVM optimizer/backend, assemble, or link. Source files are read before timing starts.
//
// Three workloads, each measured in all four combinations of the two optimizations
// (process cache on/off x frontier-only specialization on/off):
//   cold    each input compiled once, process cache cleared at the start of the pass
//   repeat  every input compiled --rounds times in one process (round-major order)
//   single  each input compiled once, process cache cleared before every input: what one
//           `noria` invocation per program gets, since the cache only lives in-process
//
// Every configuration must emit byte-identical IR (compared by hash) for every input, otherwise
// the benchmark fails: the switches are only allowed to change cost, not output.
//
// Usage: noria_bench [--inputs DIR] [--stdlib DIR] [--rounds N] [--trials N] [--csv FILE]

#include "noria/Compiler.hpp"
#include "noria/CompilerCache.hpp"

#include <algorithm>
#include <chrono>
#include <cstdlib>
#include <exception>
#include <filesystem>
#include <fstream>
#include <functional>
#include <iomanip>
#include <iostream>
#include <sstream>
#include <string>
#include <vector>

namespace fs = std::filesystem;

namespace {

  struct Input {
    std::string name;
    std::string source;
  };

  struct Config {
    std::string workload;
    bool cache;
    bool frontier;
    std::size_t rounds;
    bool freshCachePerInput = false;
  };

  struct Settings {
    fs::path inputs = "examples/basic";
    fs::path stdlib = "stdlib";
    std::size_t rounds = 100;
    std::size_t trials = 5;
    fs::path csv;
  };

  std::string readFile(const fs::path& path) {
    std::ifstream file(path, std::ios::binary);
    std::ostringstream buffer;
    buffer << file.rdbuf();
    return buffer.str();
  }

  Settings parseArgs(int argc, char** argv) {
    Settings settings;
    for (int index = 1; index < argc; ++index) {
      const std::string arg = argv[index];
      auto next = [&]() -> std::string {
        if (index + 1 >= argc) {
          std::cerr << "missing value after " << arg << '\n';
          std::exit(2);
        }
        return argv[++index];
      };
      if (arg == "--inputs") {
        settings.inputs = next();
      } else if (arg == "--stdlib") {
        settings.stdlib = next();
      } else if (arg == "--rounds") {
        settings.rounds = std::stoul(next());
      } else if (arg == "--trials") {
        settings.trials = std::stoul(next());
      } else if (arg == "--csv") {
        settings.csv = next();
      } else {
        std::cerr << "usage: noria_bench [--inputs DIR] [--stdlib DIR] [--rounds N] "
                     "[--trials N] [--csv FILE]\n";
        std::exit(arg == "--help" ? 0 : 2);
      }
    }
    settings.stdlib = fs::absolute(settings.stdlib);
    if (settings.rounds == 0 || settings.trials == 0) {
      std::cerr << "--rounds and --trials must be positive\n";
      std::exit(2);
    }
    return settings;
  }

  noria::CompileOptions optionsFor(const Settings& settings, const Input& input, bool cache,
                                   bool frontier) {
    noria::CompileOptions options;
    options.stdlibRoot = settings.stdlib;
    options.rootFileName = input.name;
    options.useProcessCache = cache;
    options.frontierOnlySpecialization = frontier;
    return options;
  }

  std::size_t compileIr(const Settings& settings, const Input& input, bool cache, bool frontier) {
    const noria::PipelineOutput output = noria::compileSource(
        input.source, noria::StopAfter::Ir, optionsFor(settings, input, cache, frontier));
    return std::hash<std::string>{}(output.LLVM);
  }

  // Returns total seconds spent inside compileSource. Fails on any IR mismatch.
  double runPass(const Settings& settings, const std::vector<Input>& inputs, const Config& config,
                 const std::vector<std::size_t>& referenceHashes) {
    noria::processCompilerCache().clear();
    std::chrono::steady_clock::duration total{};
    for (std::size_t round = 0; round < config.rounds; ++round) {
      for (std::size_t index = 0; index < inputs.size(); ++index) {
        if (config.freshCachePerInput) {
          noria::processCompilerCache().clear(); // untimed: a new process starts empty
        }
        const auto start = std::chrono::steady_clock::now();
        std::size_t hash = 0;
        try {
          hash = compileIr(settings, inputs[index], config.cache, config.frontier);
        } catch (const std::exception& error) {
          std::cerr << "compile failed: " << inputs[index].name << " (workload=" << config.workload
                    << " cache=" << config.cache << " frontier=" << config.frontier
                    << "): " << error.what() << '\n';
          std::exit(1);
        }
        total += std::chrono::steady_clock::now() - start;
        if (hash != referenceHashes[index]) {
          std::cerr << "IR mismatch: " << inputs[index].name << " (workload=" << config.workload
                    << " cache=" << config.cache << " frontier=" << config.frontier
                    << " round=" << round << ")\n";
          std::exit(1);
        }
      }
    }
    return std::chrono::duration<double>(total).count();
  }

  double median(std::vector<double> values) {
    std::sort(values.begin(), values.end());
    const std::size_t mid = values.size() / 2;
    return values.size() % 2 == 1 ? values[mid] : (values[mid - 1] + values[mid]) / 2.0;
  }

  const char* onOff(bool value) { return value ? "on" : "off"; }

} // namespace

int main(int argc, char** argv) {
  const Settings settings = parseArgs(argc, argv);

  std::vector<fs::path> paths;
  for (const fs::directory_entry& entry : fs::directory_iterator(settings.inputs)) {
    if (entry.is_regular_file() && entry.path().extension() == ".noria") {
      paths.push_back(entry.path());
    }
  }
  std::sort(paths.begin(), paths.end());

  // Keep inputs that compile to IR. Reference hashes use the production configuration
  // (cache off so no state leaks into the reference; cache does not change output).
  std::vector<Input> inputs;
  std::vector<std::size_t> referenceHashes;
  std::vector<std::string> skipped;
  for (const fs::path& path : paths) {
    Input input{path.filename().string(), readFile(path)};
    try {
      referenceHashes.push_back(compileIr(settings, input, false, true));
      inputs.push_back(std::move(input));
    } catch (const std::exception&) {
      skipped.push_back(input.name);
    }
  }
  if (inputs.empty()) {
    std::cerr << "no inputs compiled from " << settings.inputs << '\n';
    return 1;
  }

  std::vector<Config> configs;
  for (const auto& [workload, rounds] : std::vector<std::pair<std::string, std::size_t>>{
           {"cold", 1}, {"repeat", settings.rounds}, {"single", 1}}) {
    for (bool frontier : {false, true}) {
      for (bool cache : {false, true}) {
        configs.push_back({workload, cache, frontier, rounds, workload == "single"});
      }
    }
  }

  std::cout << "inputs: " << inputs.size() << " from " << settings.inputs.string() << " ("
            << skipped.size() << " skipped: do not compile to IR)\n";
  for (const std::string& name : skipped) {
    std::cout << "  skipped " << name << '\n';
  }
  std::cout << "repeat rounds: " << settings.rounds << ", trials: " << settings.trials
            << " (configs interleaved per trial; median reported)\n";
  std::cout << "timed: compileSource(StopAfter::Ir), i.e. lex + parse + imports + typecheck + "
               "monomorphize + LLVM IR text; not timed: LLVM opt/codegen, linking, file I/O\n\n";

  // Untimed warm-up pass so allocator/page-fault effects do not land on the first config.
  (void)runPass(settings, inputs, {"warmup", false, true, 1}, referenceHashes);

  std::vector<std::vector<double>> samples(configs.size());
  for (std::size_t trial = 0; trial < settings.trials; ++trial) {
    for (std::size_t index = 0; index < configs.size(); ++index) {
      samples[index].push_back(runPass(settings, inputs, configs[index], referenceHashes));
    }
    std::cerr << "trial " << trial + 1 << "/" << settings.trials << " done\n";
  }

  std::ofstream csv;
  if (!settings.csv.empty()) {
    csv.open(settings.csv);
    csv << "workload,cache,frontier_only,compilations,trial,seconds\n";
  }

  std::cout << "| Workload | Process cache | Frontier-only | Compilations | Median | Min | Max | "
               "vs. both off |\n";
  std::cout << "| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |\n";
  std::cout << std::fixed;
  for (std::size_t index = 0; index < configs.size(); ++index) {
    const Config& config = configs[index];
    const std::size_t baselineIndex = index - (index % 4); // both-off config of this workload
    const double med = median(samples[index]);
    const double baseline = median(samples[baselineIndex]);
    const auto [lo, hi] = std::minmax_element(samples[index].begin(), samples[index].end());
    const std::size_t compilations = config.rounds * inputs.size();
    std::cout << "| " << config.workload << " | " << onOff(config.cache) << " | "
              << onOff(config.frontier) << " | " << compilations << " | " << std::setprecision(3)
              << med << "s | " << *lo << "s | " << *hi << "s | " << std::setprecision(2)
              << baseline / med << "x |\n";
    if (csv.is_open()) {
      for (std::size_t trial = 0; trial < samples[index].size(); ++trial) {
        csv << config.workload << ',' << onOff(config.cache) << ',' << onOff(config.frontier) << ','
            << compilations << ',' << trial + 1 << ',' << std::setprecision(6)
            << samples[index][trial] << '\n';
      }
    }
  }
  return 0;
}
