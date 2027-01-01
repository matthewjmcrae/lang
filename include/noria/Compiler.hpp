#pragma once

#include "noria/Ast.hpp"
#include "noria/Token.hpp"

#include <filesystem>
#include <optional>
#include <string>
#include <string_view>
#include <vector>

namespace noria {

  enum class StopAfter { Tokens, Ast, Typed, Ir };

  // Wall time of each pipeline phase, in the order the phases ran (`noria --time-phases`).
  struct PhaseTiming {
    std::string phase;
    double seconds = 0.0;
  };

  struct PhaseTimings {
    std::vector<PhaseTiming> phases;
  };

  struct CompileOptions {
    std::optional<std::filesystem::path> stdlibRoot;
    std::string rootFileName;

    // Benchmark/diagnostic switches. The defaults are the production pipeline; bench/ turns
    // them off to measure each optimization in isolation (see docs/PERFORMANCE.md).
    //  - useProcessCache: reuse parsed stdlib modules and stdlib specializations across
    //    compileSource calls in this process (processCompilerCache()).
    //  - frontierOnlySpecialization: type-check only the specializations emitted in each
    //    monomorphization round. When false, every round also re-checks every specialization
    //    emitted in earlier rounds (the pre-worklist cost model). Output is identical.
    bool useProcessCache = true;
    bool frontierOnlySpecialization = true;

    // Write line-number debug info into the IR (`noria -g`): which source file, line and column
    // each instruction came from. Off by default, and the IR is then unchanged.
    bool debugInfo = false;

    // When set, compileSource appends the time of each phase it runs (lex, parse, imports,
    // typecheck, monomorphize, ir). Not owned; null (the default) records nothing.
    PhaseTimings* phaseTimings = nullptr;
  };

  struct PipelineOutput {
    std::vector<Token> tokens;
    ast::Module module;
    std::string LLVM;

    PipelineOutput() = default;
    PipelineOutput(PipelineOutput&&) = default;
    PipelineOutput& operator=(PipelineOutput&&) = default;
    PipelineOutput(const PipelineOutput&) = delete;
    PipelineOutput& operator=(const PipelineOutput&) = delete;
  };

  PipelineOutput compileSource(std::string_view source, StopAfter stopAfter,
                               const CompileOptions& options = {});

} // namespace noria
