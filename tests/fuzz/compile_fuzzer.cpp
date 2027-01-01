#include "noria/Compiler.hpp"
#include "noria/CompilerCache.hpp"
#include "noria/Diagnostic.hpp"

#ifdef NORIA_FUZZ_VERIFY_IR
#include "verify_ir.hpp"

#include <cstdio>
#include <cstdlib>
#endif

#include <exception>
#include <stddef.h>
#include <stdint.h>
#include <string>
#include <string_view>

// This file builds two fuzz targets:
//   noria_compile_fuzzer  compiles the input and stops at IR
//   noria_ir_fuzzer       (NORIA_FUZZ_VERIFY_IR) also asks opt whether that IR is valid

#ifdef NORIA_FUZZ_VERIFY_IR
namespace {

  // A compile that succeeded must have produced IR that LLVM accepts.
  void requireValidIr(std::string_view ir) {
    // NORIA_FUZZ_OPT overrides the opt found when the fuzzer was configured.
    const char* optPath = std::getenv("NORIA_FUZZ_OPT");
    if (optPath == nullptr || optPath[0] == '\0') {
      optPath = NORIA_FUZZ_OPT_PATH;
    }

    // Both failures end in std::abort(), not __builtin_trap(): libFuzzer saves the failing
    // input on SIGABRT on every platform. On arm64 a trap raises SIGTRAP, which the libFuzzer
    // in LLVM 15 does not intercept, so the input would not be saved.
    switch (noria::fuzz::checkIr(ir, optPath)) {
      case noria::fuzz::IrCheck::Valid:
        return;
      case noria::fuzz::IrCheck::Invalid:
        std::fputs("noria_ir_fuzzer: the compiler accepted this input but emitted IR that opt "
                   "rejects (message above)\n",
                   stderr);
        std::abort();
      case noria::fuzz::IrCheck::ToolFailed:
        // Not a compiler bug, but carrying on would silently check nothing.
        std::fprintf(stderr,
                     "noria_ir_fuzzer: could not run '%s -passes=verify'; set NORIA_FUZZ_OPT\n",
                     optPath);
        std::abort();
    }
  }

} // namespace
#endif

// libFuzzer's entry point. Its API fixes the signature, including the plain `int` return.
extern "C" int LLVMFuzzerTestOneInput(const uint8_t* data, size_t size) {
  // tests/fuzz/fuzz.sh caps input length with -max_len (tests/fuzz/compile_fuzzer.options).
  // libFuzzer starts with an empty input; there is nothing to compile in it.
  if (data == nullptr || size == 0) {
    return 0;
  }

  // Without a stdlib root, compileSource rejects every input that has an `import`, and the
  // module resolver and standard library are never reached. CMake bakes in the repo's
  // stdlib, so a finding reproduces from any working directory.
  static const noria::CompileOptions options = [] {
    noria::CompileOptions result;
    result.stdlibRoot = NORIA_FUZZ_STDLIB_DIR;
    return result;
  }();

  const std::string_view source(reinterpret_cast<const char*>(data), size);
  // Each input starts from an empty cache, so its result does not depend on earlier inputs.
  noria::processCompilerCache().clear();

  noria::PipelineOutput output;
  try {
    output = noria::compileSource(source, noria::StopAfter::Ir, options);
  } catch (const noria::CompileError&) {
    // Expected for invalid inputs.
    return 0;
  } catch (const std::exception&) {
    // Unexpected C++ exception: treat as a fuzzer finding.
    __builtin_trap();
  } catch (...) {
    __builtin_trap();
  }

#ifdef NORIA_FUZZ_VERIFY_IR
  requireValidIr(output.LLVM);
#endif

  return 0;
}
