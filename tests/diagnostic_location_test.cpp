#include "noria/Diagnostic.hpp"

#include "TestSupport.hpp"

namespace {

  using noria::test::expectEqual;

  void formatsLocationWithoutFile() {
    noria::SourceLocation noFile;
    noFile.line = 1;
    noFile.column = 2;
    expectEqual(noria::formatDiagnostic(noFile, "msg"), "1:2: msg", "line/column without file");
    expectEqual(noria::formatDiagnostic(noFile, noria::DiagnosticStage::Lexer, "msg"),
                "1:2: lexer: msg", "stage without file");
  }

  void formatsLocationWithFile() {
    noria::SourceLocation withFile;
    withFile.file = "std::mathx";
    withFile.line = 3;
    withFile.column = 4;
    expectEqual(noria::formatDiagnostic(withFile, "err"), "std::mathx:3:4: err",
                "file without stage");
    expectEqual(noria::formatDiagnostic(withFile, noria::DiagnosticStage::TypeCheck, "err"),
                "std::mathx:3:4: typecheck: err", "file with stage");
  }

} // namespace

int main() {
  noria::test::runTestCase("location without file", formatsLocationWithoutFile);
  noria::test::runTestCase("location with file", formatsLocationWithFile);
  return noria::test::finish();
}
