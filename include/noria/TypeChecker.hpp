#pragma once

#include "noria/Monomorphize.hpp"
#include "noria/ModuleResolver.hpp"
#include "noria/TestMode.hpp"
#include "noria/Types.hpp"

#include <cstddef>
#include <memory>
#include <string>
#include <vector>

namespace noria {

  struct FunctionSignature {
    Type returnType;
    std::vector<Type> parameterTypes;
    // True when the function can return INVALID_INPUT, so callers must check or propagate it.
    bool canReturnInvalidInput = false;
  };

  class TypeChecker {
  public:
    TypeChecker();
    ~TypeChecker();
    TypeChecker(const TypeChecker&) = delete;
    TypeChecker& operator=(const TypeChecker&) = delete;
    TypeChecker(TypeChecker&&) noexcept;
    TypeChecker& operator=(TypeChecker&&) noexcept;

    // With TestMode::Strip, `test` declarations are checked and then removed from the module.
    void check(ast::Module& module, const SymbolOrigins& symbolOrigins = {},
               TestMode testMode = TestMode::Strip);
    void checkSpecializationFrontier(const ast::Module& module, std::size_t firstNewStruct,
                                     std::size_t firstNewFunction,
                                     const SymbolOrigins& symbolOrigins = {});
    // Re-runs body checking for already-collected concrete functions in [first, last).
    // Used only when frontier-only specialization is disabled for benchmarking.
    void recheckSpecializedFunctions(const ast::Module& module, std::size_t firstFunction,
                                     std::size_t lastFunction);
    void registerFunctionSpecialization(std::string mangledName, std::vector<Type> typeArgs);
    void registerStructSpecialization(std::string mangledName, std::vector<Type> typeArgs);
    std::vector<SpecializationRequest> takeSpecializationRequests();
    std::vector<StructSpecializationRequest> takeStructSpecializationRequests() const;

  private:
    class Impl;
    std::unique_ptr<Impl> impl_;
  };

} // namespace noria
