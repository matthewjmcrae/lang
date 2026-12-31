#pragma once

#include "noria/Token.hpp"

#include <stdexcept>
#include <string>
#include <string_view>

namespace noria {

  enum class DiagnosticStage { Lexer, TypeCheck, Import, Monomorphize, Codegen };

  std::string formatDiagnostic(SourceLocation location, std::string_view message);
  std::string formatDiagnostic(SourceLocation location, DiagnosticStage stage,
                               std::string_view message);

  class CompileError : public std::runtime_error {
  public:
    explicit CompileError(const std::string& message) : std::runtime_error(message) {}
  };

  // Reports a broken compiler invariant, which valid or invalid user input must never reach.
  // Throws a CompileError reading "<stage>: internal error: <message>", so a compiler bug always
  // carries the same prefix and is never mistaken for a user diagnostic.
  [[noreturn]] void internalError(DiagnosticStage stage, std::string_view message);
  [[noreturn]] void internalError(SourceLocation location, DiagnosticStage stage,
                                  std::string_view message);

  // The shared internal-error message for a function that reached a stage without a return type.
  std::string unresolvedReturnTypeMessage(std::string_view functionName);

} // namespace noria
