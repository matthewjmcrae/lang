// Shared support for the C++ unit tests: checks that report the file:line of the
// failing check, one failure count per test executable, and a runner that keeps
// going when a test case throws.
//
// Usage: write each test case as a function, run it with runTestCase, and end main
// with `return noria::test::finish();`.
#pragma once

#include <cstdlib>
#include <exception>
#include <iostream>
#include <ostream>
#include <source_location>
#include <stdint.h>
#include <string_view>

namespace noria::test {

  // Failed checks plus test cases that threw, in this test executable.
  inline uint32_t failureCount = 0;

  // Counts a failure and starts its message with the file:line it belongs to.
  // The caller writes the rest of the line.
  inline std::ostream& reportFailure(std::source_location location) {
    ++failureCount;
    return std::cerr << location.file_name() << ':' << location.line() << ": FAIL: ";
  }

  inline void expect(bool condition, std::string_view message,
                     std::source_location location = std::source_location::current()) {
    if (!condition) {
      reportFailure(location) << message << '\n';
    }
  }

  inline void expectEqual(std::string_view actual, std::string_view expected,
                          std::string_view message,
                          std::source_location location = std::source_location::current()) {
    if (actual != expected) {
      reportFailure(location) << message << " (expected '" << expected << "', got '" << actual
                              << "')\n";
    }
  }

  // Runs one test case. An exception that escapes it counts as a failure, reported
  // at the runTestCase call, and the remaining test cases still run.
  template <typename TestCase>
  void runTestCase(std::string_view caseName, TestCase testCase,
                   std::source_location location = std::source_location::current()) {
    try {
      testCase();
    } catch (const std::exception& error) {
      reportFailure(location) << "test case '" << caseName << "' threw: " << error.what() << '\n';
    } catch (...) {
      reportFailure(location) << "test case '" << caseName
                              << "' threw something not derived from std::exception\n";
    }
  }

  // Prints the failure count and returns main's exit status (an int, as main returns).
  inline int finish() {
    if (failureCount != 0) {
      std::cerr << failureCount << " test failure(s)\n";
      return EXIT_FAILURE;
    }
    return EXIT_SUCCESS;
  }

} // namespace noria::test
