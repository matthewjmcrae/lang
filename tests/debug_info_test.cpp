#include "noria/Compiler.hpp"

#include <cstdlib>
#include <iostream>
#include <stddef.h>
#include <stdint.h>
#include <string>
#include <string_view>

namespace {

  int failures = 0;

  void expect(bool condition, const char* message) {
    if (!condition) {
      std::cerr << "FAIL: " << message << '\n';
      ++failures;
    }
  }

  // Line and column numbers below are positions in this text. `bump` is called twice on line 6,
  // at columns 20 and 30. `temp` is a managed local, so the `if` block ends with a drop.
  constexpr std::string_view source = "fn bump(x: i32) -> i32 {\n"
                                      "  return x + 1;\n"
                                      "}\n"
                                      "\n"
                                      "fn main() -> i32 {\n"
                                      "  let total: i32 = bump(1) + bump(2);\n"
                                      "  if total > 0 {\n"
                                      "    let temp: [i32] = [10, 20, 30];\n"
                                      "    total = temp[1];\n"
                                      "  }\n"
                                      "  return total;\n"
                                      "}\n";

  std::string compileToIr(std::string_view program, bool debugInfo) {
    noria::CompileOptions options;
    options.rootFileName = "prog.noria";
    options.debugInfo = debugInfo;
    return noria::compileSource(program, noria::StopAfter::Ir, options).LLVM;
  }

  // A program whose line 3 holds statements far past column 65535, the largest column LLVM
  // accepts.
  std::string sourceWithVeryLongLine() {
    std::string program = "fn main() -> i32 {\n"
                          "  let a: i32 = 0;\n"
                          " ";
    for (uint32_t statement = 0; statement < 7000; ++statement) {
      program += " a = a + 1;";
    }
    program += "\n"
               "  return a;\n"
               "}\n";
    return program;
  }

  // The largest `column:` value in the IR's debug locations.
  uint32_t largestColumn(std::string_view ir) {
    constexpr std::string_view marker = "column: ";
    uint32_t largest = 0;
    size_t position = 0;
    while ((position = ir.find(marker, position)) != std::string_view::npos) {
      position += marker.size();
      const std::string digits(ir.substr(position, 10));
      const uint32_t column = static_cast<uint32_t>(std::strtoul(digits.c_str(), nullptr, 10));
      if (column > largest) {
        largest = column;
      }
    }
    return largest;
  }

  // The first line of `ir`, at or after `from`, that contains `needle`. Empty when there is none.
  std::string_view lineContaining(std::string_view ir, std::string_view needle, size_t from = 0) {
    const size_t found = ir.find(needle, from);
    if (found == std::string_view::npos) {
      return {};
    }
    const size_t lineStart = ir.rfind('\n', found) + 1; // npos + 1 wraps to 0: the first line
    const size_t lineEnd = ir.find('\n', found);
    return ir.substr(lineStart, lineEnd - lineStart);
  }

  // The metadata node that the `!dbg !N` at the end of `irLine` names: the text after `!N = `.
  // Empty when the line has no `!dbg` or the node is missing.
  std::string_view debugNodeOf(std::string_view ir, std::string_view irLine) {
    constexpr std::string_view marker = "!dbg ";
    const size_t markerStart = irLine.rfind(marker);
    if (markerStart == std::string_view::npos) {
      return {};
    }
    std::string_view nodeName = irLine.substr(markerStart + marker.size());
    nodeName = nodeName.substr(0, nodeName.find(' '));

    const std::string definition = "\n" + std::string(nodeName) + " = ";
    const size_t definitionStart = ir.find(definition);
    if (definitionStart == std::string_view::npos) {
      return {};
    }
    const size_t nodeStart = definitionStart + definition.size();
    return ir.substr(nodeStart, ir.find('\n', nodeStart) - nodeStart);
  }

  bool contains(std::string_view text, std::string_view needle) {
    return text.find(needle) != std::string_view::npos;
  }

} // namespace

int main() {
  const std::string ir = compileToIr(source, true);
  // The runtime helpers come first in the IR and carry no debug info, so searches start at the
  // program's own functions.
  const size_t bumpStart = ir.find("define i32 @bump(");
  const size_t mainStart = ir.find("define i32 @main(");
  expect(bumpStart != std::string::npos && mainStart != std::string::npos,
         "the -g IR defines bump and main");

  {
    const std::string_view subprogram = debugNodeOf(ir, lineContaining(ir, "define i32 @bump("));
    expect(contains(subprogram, "!DISubprogram(name: \"bump\"") && contains(subprogram, "line: 1,"),
           "a function's define line names a DISubprogram with its name and line");
  }

  {
    const std::string_view returned = debugNodeOf(ir, lineContaining(ir, "ret i32", bumpStart));
    expect(contains(returned, "!DILocation(line: 2, column: 3,"),
           "a statement's instructions carry the statement's line and column");
  }

  {
    const std::string_view first = debugNodeOf(ir, lineContaining(ir, "call i32 @bump(i32 1)"));
    const std::string_view second = debugNodeOf(ir, lineContaining(ir, "call i32 @bump(i32 2)"));
    expect(contains(first, "!DILocation(line: 6, column: 20,"),
           "a call carries the line and column of its own expression");
    expect(contains(second, "!DILocation(line: 6, column: 30,"),
           "two calls on one line are told apart by column");
  }

  {
    // The only `free` in main is the drop of `temp` at the closing brace of the `if` block.
    const std::string_view drop =
        debugNodeOf(ir, lineContaining(ir, "call void @free(", mainStart));
    const std::string_view leave =
        debugNodeOf(ir, lineContaining(ir, "br label %if.end", mainStart));
    expect(contains(drop, "!DILocation(line: 0,"),
           "the drop at the end of an if block is on line 0");
    expect(contains(leave, "!DILocation(line: 0,"),
           "the branch that leaves an if block is on line 0");
  }

  {
    const std::string longLineIr = compileToIr(sourceWithVeryLongLine(), true);
    expect(largestColumn(longLineIr) > 60000 && largestColumn(longLineIr) <= 65535,
           "columns are recorded up to LLVM's limit of 65535 and not beyond");
    expect(contains(longLineIr, "!DILocation(line: 3, scope:"),
           "a position past column 65535 keeps its line and drops the column");
  }

  {
    const std::string plain = compileToIr(source, false);
    expect(!contains(plain, "!dbg") && !contains(plain, "!llvm.dbg.cu"),
           "without debugInfo the IR carries no debug metadata");
  }

  if (failures != 0) {
    std::cerr << failures << " debug info test failure(s)\n";
    return EXIT_FAILURE;
  }

  return EXIT_SUCCESS;
}
