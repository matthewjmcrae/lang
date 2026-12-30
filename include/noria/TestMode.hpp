#pragma once

#include <stdint.h>

namespace noria {

  // Whether a compile keeps `test` declarations. A normal build type-checks tests and then
  // drops them, with any specializations only they requested. `noria test` keeps them and
  // emits a test runner in place of the program's `main`.
  enum class TestMode : uint8_t {
    Strip,
    Run,
  };

} // namespace noria
