#include "TypeCheckerInternal.hpp"

#include "noria/Diagnostic.hpp"

#include <algorithm>
#include <utility>

namespace noria::typecheck_detail {

  void ScopeStack::pop() {
    scopes_.pop_back();
    if (!invalidLocals_.empty()) {
      std::erase_if(invalidLocals_, [&](const InvalidLocal& local) {
        return local.scopeIndex >= scopes_.size();
      });
    }
  }

  std::optional<size_t> ScopeStack::scopeIndexOf(const std::string& name) const {
    for (size_t index = scopes_.size(); index > 0; --index) {
      if (scopes_[index - 1].contains(name)) {
        return index - 1;
      }
    }
    return std::nullopt;
  }

  bool ScopeStack::isInvalid(const std::string& name) const {
    if (invalidLocals_.empty()) {
      return false;
    }
    const std::optional<size_t> scopeIndex = scopeIndexOf(name);
    return scopeIndex && isInvalid(InvalidLocal{*scopeIndex, name});
  }

  bool ScopeStack::isInvalid(const InvalidLocal& local) const {
    return std::any_of(invalidLocals_.begin(), invalidLocals_.end(),
                       [&](const InvalidLocal& existing) {
                         return existing.scopeIndex == local.scopeIndex &&
                                existing.name == local.name;
                       });
  }

  std::optional<ScopeStack::InvalidLocal> ScopeStack::markInvalid(const std::string& name) {
    const std::optional<size_t> scopeIndex = scopeIndexOf(name);
    if (!scopeIndex) {
      return std::nullopt;
    }
    InvalidLocal local{*scopeIndex, name};
    if (!isInvalid(local)) {
      invalidLocals_.push_back(local);
    }
    return local;
  }

  void ScopeStack::clearInvalid(const std::string& name) {
    if (invalidLocals_.empty()) {
      return;
    }
    const std::optional<size_t> scopeIndex = scopeIndexOf(name);
    if (!scopeIndex) {
      return;
    }
    std::erase_if(invalidLocals_, [&](const InvalidLocal& local) {
      return local.scopeIndex == *scopeIndex && local.name == name;
    });
  }

  void ScopeStack::addInvalidLocals(const std::vector<InvalidLocal>& locals) {
    for (const InvalidLocal& local : locals) {
      if (!isInvalid(local)) {
        invalidLocals_.push_back(local);
      }
    }
  }

  bool ScopeStack::declare(const std::string& name, Type type) {
    if (scopes_.empty()) {
      push();
    }

    Scope& scope = scopes_.back();
    if (scope.contains(name)) {
      return false;
    }
    scope.emplace(name, std::move(type));
    return true;
  }

  Type ScopeStack::lookup(const std::string& name, SourceLocation location) const {
    for (auto scope = scopes_.rbegin(); scope != scopes_.rend(); ++scope) {
      const auto local = scope->find(name);
      if (local != scope->end()) {
        return local->second;
      }
    }
    throw CompileError(formatDiagnostic(location, DiagnosticStage::TypeCheck,
                                        "unknown local variable '" + name + "'"));
  }

  void SpecializationRegistry::registerFunction(std::string name, std::vector<Type> typeArgs) {
    functionTypeArgs_.emplace(std::move(name), std::move(typeArgs));
  }

  void SpecializationRegistry::registerStruct(std::string name, std::vector<Type> typeArgs) {
    structTypeArgs_.emplace(std::move(name), std::move(typeArgs));
  }

  void SpecializationRegistry::clearRequests() {
    functionRequests_.clear();
    structRequests_.clear();
  }

  std::vector<SpecializationRequest> SpecializationRegistry::takeFunctionRequests() {
    std::vector<SpecializationRequest> requests;
    requests.swap(functionRequests_);
    return requests;
  }

  std::vector<StructSpecializationRequest> SpecializationRegistry::takeStructRequests() const {
    std::vector<StructSpecializationRequest> requests;
    requests.swap(structRequests_);
    return requests;
  }

  void SpecializationRegistry::recordFunctionRequest(SpecializationRequest request) {
    functionRequests_.push_back(std::move(request));
  }

  void SpecializationRegistry::recordStructRequest(StructSpecializationRequest request) {
    structRequests_.push_back(std::move(request));
  }

  void SpecializationRegistry::truncateRequests(size_t functionCount, size_t structCount) {
    if (functionCount > functionRequests_.size() || structCount > structRequests_.size()) {
      throw CompileError("typecheck: internal error: invalid specialization request count");
    }
    functionRequests_.resize(functionCount);
    structRequests_.resize(structCount);
  }

  const std::unordered_map<std::string, std::vector<Type>>&
  SpecializationRegistry::functionTypeArgs() const {
    return functionTypeArgs_;
  }

  const std::unordered_map<std::string, std::vector<Type>>&
  SpecializationRegistry::structTypeArgs() const {
    return structTypeArgs_;
  }

} // namespace noria::typecheck_detail
