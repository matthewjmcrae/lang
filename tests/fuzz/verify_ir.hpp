#pragma once

#include <string_view>

namespace noria::fuzz {

  enum class IrCheck {
    Valid,      // opt accepted the IR
    Invalid,    // opt rejected the IR; its message is on stderr
    ToolFailed, // opt could not be started, or ended in some other way
  };

  // Asks LLVM whether `ir` is valid by piping it to `<optPath> -passes=verify`. Nothing is
  // optimised or run, so this finds invalid IR, not wrong-but-valid IR. opt writes its
  // error message straight to this process's stderr.
  IrCheck checkIr(std::string_view ir, const char* optPath);

} // namespace noria::fuzz
