#include "noria/Diagnostic.hpp"

namespace noria {

  namespace {

    constexpr std::string_view internalErrorPrefix = "internal error: ";

    const char* stageLabel(DiagnosticStage stage) {
      switch (stage) {
      case DiagnosticStage::Lexer:
        return "lexer";
      case DiagnosticStage::TypeCheck:
        return "typecheck";
      case DiagnosticStage::Import:
        return "import";
      case DiagnosticStage::Monomorphize:
        return "monomorphize";
      case DiagnosticStage::Codegen:
        return "codegen";
      }
      return "";
    }

    std::string formatLocationPrefix(SourceLocation location) {
      if (location.file.empty()) {
        return std::to_string(location.line) + ":" + std::to_string(location.column) + ": ";
      }
      return location.file + ":" + std::to_string(location.line) + ":" +
             std::to_string(location.column) + ": ";
    }

    std::string formatInternalError(DiagnosticStage stage, std::string_view message) {
      std::string text(stageLabel(stage));
      text += ": ";
      text += internalErrorPrefix;
      text += message;
      return text;
    }

  } // namespace

  std::string formatDiagnostic(SourceLocation location, std::string_view message) {
    return formatLocationPrefix(location) + std::string(message);
  }

  std::string formatDiagnostic(SourceLocation location, DiagnosticStage stage,
                               std::string_view message) {
    return formatLocationPrefix(location) + stageLabel(stage) + ": " + std::string(message);
  }

  [[noreturn]] void internalError(DiagnosticStage stage, std::string_view message) {
    throw CompileError(formatInternalError(stage, message));
  }

  [[noreturn]] void internalError(SourceLocation location, DiagnosticStage stage,
                                  std::string_view message) {
    throw CompileError(formatLocationPrefix(location) + formatInternalError(stage, message));
  }

  std::string unresolvedReturnTypeMessage(std::string_view functionName) {
    return "function '" + std::string(functionName) + "' has an unresolved return type";
  }

} // namespace noria
