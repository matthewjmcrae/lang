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

  const std::string_view source(reinterpret_cast<const char*>(data), size);
  noria::processCompilerCache().clear();

  try {
    (void)noria::compileSource(source, noria::StopAfter::Ir);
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
