#include "noria/Compiler.hpp"
#include "noria/CompilerCache.hpp"
#include "noria/Diagnostic.hpp"

#include <exception>
#include <stddef.h>
#include <stdint.h>
#include <string>
#include <string_view>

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

  try {
    (void)noria::compileSource(source, noria::StopAfter::Ir, options);
  } catch (const noria::CompileError&) {
    // Expected for invalid inputs.
  } catch (const std::exception&) {
    // Unexpected C++ exception: treat as a fuzzer finding.
    __builtin_trap();
  } catch (...) {
    __builtin_trap();
  }

  return 0;
}
