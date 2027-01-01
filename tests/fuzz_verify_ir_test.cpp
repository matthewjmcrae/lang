// Checks the IR validity check the second fuzz target relies on (tests/fuzz/verify_ir.cpp).
// Run as: fuzz_verify_ir_test <path to opt>. With an empty path the test is skipped, unless
// NORIA_REQUIRE_LLVM_TOOLS=1 makes a missing tool an error, as in tests/run_examples.sh.

#include "fuzz/verify_ir.hpp"

#include <cstdlib>
#include <iostream>
#include <stdint.h>
#include <string_view>

namespace {

  uint32_t failures = 0;

  void expect(bool condition, const char* message) {
    if (!condition) {
      std::cerr << "FAIL: " << message << '\n';
      ++failures;
    }
  }

} // namespace

int main(int argc, char** argv) {
  const std::string_view optPath = argc == 2 ? argv[1] : "";
  if (optPath.empty()) {
    const char* required = std::getenv("NORIA_REQUIRE_LLVM_TOOLS");
    if (required != nullptr && std::string_view(required) == "1") {
      std::cerr << "FAIL: opt is required when NORIA_REQUIRE_LLVM_TOOLS is enabled\n";
      return EXIT_FAILURE;
    }
    std::cerr << "[noria-tests] skip fuzz IR check: opt not found; set LLVM_BIN and reconfigure\n";
    return EXIT_SUCCESS;
  }

  using noria::fuzz::checkIr;
  using noria::fuzz::IrCheck;

  expect(checkIr("define i32 @main() {\n  ret i32 0\n}\n", argv[1]) == IrCheck::Valid,
         "valid IR is accepted");

  // The shape of #86: two values with the same name in one function.
  expect(checkIr("define i32 @main() {\n"
                 "  %t0 = add i32 1, 2\n"
                 "  %t0 = add i32 3, 4\n"
                 "  ret i32 %t0\n"
                 "}\n",
                 argv[1]) == IrCheck::Invalid,
         "IR that defines a value name twice is rejected");

  expect(checkIr("define i32 @main() {\n  ret i32 0\n}\n", "/nonexistent/opt") ==
             IrCheck::ToolFailed,
         "a missing opt is reported as a tool failure, not as invalid IR");

  if (failures != 0) {
    std::cerr << failures << " fuzz IR check test failure(s)\n";
    return EXIT_FAILURE;
  }

  return EXIT_SUCCESS;
}
