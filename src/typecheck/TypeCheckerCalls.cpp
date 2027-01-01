#include "TypeCheckerInternal.hpp"

#include "noria/Builtins.hpp"
#include "noria/Constraints.hpp"
#include "noria/Diagnostic.hpp"
#include "noria/Monomorphize.hpp"
#include "noria/SemanticTables.hpp"

#include "TypeCheckerSupport.hpp"
#include <algorithm>
#include <limits>
#include <optional>
#include <sstream>
#include <unordered_map>
#include <unordered_set>

namespace noria {

  using namespace typecheck_detail;

  void ExpressionChecker::ExpressionVisitor::visit(const ast::CallExpression& call) {
    state_.calls_.requireTestCallRules(call);

    if (const BuiltinSignature* descriptor = lookupBuiltin(call.callee)) {
      state_.calls_.requireInvalidInputHandled(call, false);
      result_ = state_.calls_.checkBuiltinCall(state_, call, *descriptor);
      return;
    }

    state_.declarations_.requireFunctionCallable(call.callee, call.location);

    if (state_.driver_ != nullptr && state_.driver_->inferringReturnTypes() &&
        state_.driver_->pendingReturnTypeFunctions().contains(call.callee)) {
      throw ReturnInferencePending{};
    }

    const auto concreteFunction = state_.environment().functions.find(call.callee);
    if (concreteFunction != state_.environment().functions.end()) {
      state_.calls_.requireInvalidInputHandled(call,
                                               concreteFunction->second.canReturnInvalidInput);
      result_ = state_.calls_.checkConcreteFunctionCall(state_, call, concreteFunction->second);
      return;
    }

    const auto genericFunction = state_.environment().genericFunctions.find(call.callee);
    if (genericFunction == state_.environment().genericFunctions.end()) {
      throw CompileError(formatDiagnostic(call.location, DiagnosticStage::TypeCheck,
                                          "unknown function '" + call.callee + "'"));
    }

    // Every implementation of a family agrees on this (validateGenericFunctionFamily).
    state_.calls_.requireInvalidInputHandled(
        call, state_.declarations_.genericFunctionAt(genericFunction->second.front())
                  .canReturnInvalidInput);
    result_ = state_.calls_.checkGenericFunctionCall(state_, call, genericFunction->second,
                                                     expectedType_);
  }

  CallChecker::CallChecker(TypeCheckContext& context, TypeRelations& relations,
                           DeclarationChecker& declarations)
      : TypeCheckComponent(context), relations_(relations), declarations_(declarations) {}

  void CallChecker::requireTestCallRules(const ast::CallExpression& call) const {
    const ast::TestDecl* test = session().currentTest;
    const auto fail = [&](const std::string& message) {
      throw CompileError(formatDiagnostic(call.location, DiagnosticStage::TypeCheck, message));
    };

    const std::string_view assertName =
        builtinSignatures[static_cast<size_t>(BuiltinId::Assert)].name;

    // Runs for every call, so outside a test only cheap checks are made.
    if (test == nullptr) {
      if (call.callsTestTarget) [[unlikely]] {
        fail("'@" + call.callee + "(...)' is only allowed inside a test");
      }
      if (call.callee == assertName) [[unlikely]] {
        fail("assert is only allowed inside a test");
      }
      return;
    }

    if (call.callsTestTarget) {
      if (call.callee != test->target) {
        fail("'@" + call.callee + "' is not the target of test '" + test->name + "'");
      }
      return;
    }

    if (call.callee == assertName ||
        call.callee == builtinSignatures[static_cast<size_t>(BuiltinId::Invalid)].name) {
      return;
    }
    if (call.callee == test->target) {
      fail("call the test target as '@" + test->target + "(...)'");
    }
    const std::vector<std::string>& utilities = session().testUtilities;
    if (std::binary_search(utilities.begin(), utilities.end(), call.callee)) {
      return;
    }
    fail("test '" + test->name + "' cannot call '" + call.callee +
         "'; a test may call only its target, util functions and assert");
  }

  // A call that can return INVALID_INPUT must be acknowledged: stored and then checked with
  // `if INVALID(local)`, checked directly with `INVALID(call)`, or propagated with `?`. A test
  // may also use its target unchecked inside `assert`, which then fails on INVALID_INPUT.
  void CallChecker::requireInvalidInputHandled(const ast::CallExpression& call,
                                               bool calleeCanReturnInvalidInput) {
    const ast::Function* function = session().currentFunction;
    if (function == nullptr) {
      return;
    }
    const auto fail = [&](const std::string& message) {
      throw CompileError(formatDiagnostic(call.location, DiagnosticStage::TypeCheck, message));
    };
    // `?` would make the current function return INVALID_INPUT, so these cannot use it.
    const bool cannotPropagate = function->marker != ast::FunctionMarker::None ||
                                 function->test.has_value() || function->name == "main";

    if (call.propagatesInvalidInput) [[unlikely]] {
      if (!calleeCanReturnInvalidInput) {
        fail("'?' used on '" + call.callee + "', which cannot return INVALID_INPUT");
      }
      if (function->test) {
        fail("test '" + function->test->name + "' cannot propagate INVALID_INPUT with '?'");
      }
      if (function->name == "main") {
        fail("entry point 'main' cannot propagate INVALID_INPUT with '?'");
      }
      if (function->marker != ast::FunctionMarker::None) {
        fail("'" + std::string(ast::functionMarkerSpelling(function->marker)) + "' function '" +
             function->name + "' cannot propagate INVALID_INPUT with '?'");
      }
      return;
    }

    if (!calleeCanReturnInvalidInput) {
      return;
    }

    TypeCheckSession::InvalidInputRules& rules = session().invalidInput;
    if (&call == rules.acknowledgedCall) {
      rules.acknowledgedCallCanReturnInvalidInput = true;
      return;
    }
    if (rules.insideAssert && call.callsTestTarget) {
      return;
    }
    fail("result of '" + call.callee +
         "' may be INVALID_INPUT; store it in a local and check it with 'if INVALID(...)'" +
         (cannotPropagate ? "" : ", or propagate it with '?'"));
  }

  Type CallChecker::checkConcreteFunctionCall(ExpressionChecker& expressions,
                                              const ast::CallExpression& call,
                                              const FunctionSignature& signature) {
    if (call.arguments.size() != signature.parameterTypes.size()) {
      std::ostringstream out;
      out << "function '" << call.callee << "' expects " << signature.parameterTypes.size()
          << " argument(s), got " << call.arguments.size();
      throw CompileError(formatDiagnostic(call.location, DiagnosticStage::TypeCheck, out.str()));
    }

    for (std::size_t index{}; index < call.arguments.size(); ++index) {
      const Type expected = signature.parameterTypes[index];
      const Type actual = expressions.checkRvalue(*call.arguments[index], expected);
      if (!relations_.isAssignable(expected, actual)) {
        std::ostringstream out;
        out << "argument " << (index + 1) << " of '" << call.callee << "' expects "
            << expected.name() << ", got " << actual.name();
        throw CompileError(formatDiagnostic(call.arguments[index]->location,
                                            DiagnosticStage::TypeCheck, out.str()));
      }
    }

    return signature.returnType;
  }

  Type CallChecker::checkGenericFunctionCall(ExpressionChecker& expressions,
                                             const ast::CallExpression& call,
                                             const std::vector<std::size_t>& family,
                                             const std::optional<Type>& expectedType) {
    const bool calleeHasImplTags =
        std::any_of(family.begin(), family.end(), [&](std::size_t candidateIndex) {
          return declarations_.genericFunctionAt(candidateIndex).implTag.has_value();
        });
    const bool specializedNestedImplCall =
        calleeHasImplTags && enclosingFunctionSpecializationTypeArgs() != nullptr;

    const ast::Function& signature = declarations_.genericFunctionAt(family.front());
    std::unordered_map<std::string, Type> bindings;
    const std::vector<Type> typeArgs = inferGenericCallTypeArgs(
        expressions, call, signature, specializedNestedImplCall, expectedType, bindings);

    if (environment().activeModule == nullptr) {
      throw CompileError(
          "typecheck: internal error: generic function lookup without active module");
    }
    const ast::Function* selected = selectGenericImplementation(
        *environment().activeModule, family, findImplTag(typeArgs), call.callee, call.location);

    Substitution substitution;
    for (const auto& typeParam : selected->typeParams) {
      substitution.emplace(typeParam.name, bindings.at(typeParam.name));
    }

    relations_.checkSpecializationConstraints(call.callee, typeArgs, call.location);
    specializations().recordFunctionRequest(
        SpecializationRequest{call.callee, typeArgs, call.location, session().currentFunctionName});
    if (!selected->returnType) {
      throw CompileError("typecheck: internal error: selected generic function has no return type");
    }
    return substitute(*selected->returnType, substitution);
  }

  std::vector<Type> CallChecker::inferGenericCallTypeArgs(
      ExpressionChecker& expressions, const ast::CallExpression& call, const ast::Function& signature,
      bool seedFromSpecializedCaller, const std::optional<Type>& expectedType,
      std::unordered_map<std::string, Type>& bindings) {
    if (call.arguments.size() != signature.parameters.size()) {
      std::ostringstream out;
      out << "function '" << call.callee << "' expects " << signature.parameters.size()
          << " argument(s), got " << call.arguments.size();
      throw CompileError(formatDiagnostic(call.location, DiagnosticStage::TypeCheck, out.str()));
    }

    if (seedFromSpecializedCaller) {
      seedMatchingTypeParamsFromCaller(bindings, signature.typeParams);
    }
    for (std::size_t index{}; index < call.arguments.size(); ++index) {
      const Type actual = expressions.checkRvalue(*call.arguments[index]);
      Type expectedParam = signature.parameters[index].type;
      if (seedFromSpecializedCaller) {
        Substitution substitution(bindings.begin(), bindings.end());
        if (allTypeParamsSubstituted(expectedParam, substitution)) {
          expectedParam = substituteSpecializationType(expectedParam, substitution);
        }
      }
      relations_.unifyTypes(expectedParam, actual, bindings, call.arguments[index]->location);
    }

    seedMatchingTypeParamsFromCaller(bindings, signature.typeParams);
    if (!signature.returnType) {
      throw CompileError("typecheck: internal error: generic function has no return type");
    }
    seedUnboundTypeParamsFromExpectedType(bindings, *signature.returnType, expectedType,
                                          call.location);
    seedUnboundTypeParamsFromCaller(bindings, signature.typeParams);

    std::vector<Type> typeArgs;
    typeArgs.reserve(signature.typeParams.size());
    for (const auto& typeParam : signature.typeParams) {
      const auto bound = bindings.find(typeParam.name);
      if (bound == bindings.end()) {
        throw CompileError(
            formatDiagnostic(call.location, DiagnosticStage::TypeCheck,
                             "cannot infer type parameter '" + typeParam.name + "'"));
      }
      typeArgs.push_back(bound->second);
    }

    return typeArgs;
  }

  Type CallChecker::checkBuiltinCall(ExpressionChecker& expressions, const ast::CallExpression& call,
                                     const BuiltinSignature& descriptor) {
    requireBuiltinCallable(call, descriptor);

    if (descriptor.id == BuiltinId::Invalid) {
      return checkInvalidBuiltin(expressions, call);
    }

    if (descriptor.id == BuiltinId::Assert) {
      return checkAssertBuiltin(expressions, call, descriptor);
    }

    if (descriptor.id == BuiltinId::Len) {
      return checkLenBuiltin(expressions, call);
    }

    if (descriptor.id == BuiltinId::RtSizeof) {
      return checkRtSizeofBuiltin(call);
    }

    if (descriptor.id == BuiltinId::RtHash) {
      return checkRtHashBuiltin(expressions, call);
    }

    if (descriptor.id == BuiltinId::RtLoad) {
      return checkRtLoadBuiltin(expressions, call, descriptor);
    }

    if (descriptor.id == BuiltinId::RtStore) {
      return checkRtStoreBuiltin(expressions, call, descriptor);
    }

    if (descriptor.id == BuiltinId::RtDrop) {
      return checkRtDropBuiltin(expressions, call, descriptor);
    }

    if (descriptor.style == MismatchStyle::AllArguments) {
      return checkAllArgumentsBuiltin(expressions, call, descriptor);
    }

    return checkDeclaredBuiltinArguments(expressions, call, descriptor);
  }

  void CallChecker::requireBuiltinCallable(const ast::CallExpression& call,
                                           const BuiltinSignature& descriptor) const {
    if (descriptor.visibility == Visibility::Internal && !declarations_.isStdlibContext()) {
      throw CompileError(formatDiagnostic(call.location, DiagnosticStage::TypeCheck,
                                          "internal runtime builtin '" +
                                              std::string(descriptor.name) +
                                              "' is unavailable outside the standard library"));
    }

    if (!builtinArityMatches(descriptor, call.arguments.size())) {
      throw CompileError(formatDiagnostic(call.location, DiagnosticStage::TypeCheck,
                                          formatBuiltinArityError(descriptor)));
    }
  }

  // `INVALID(local)` is the condition of the `if` that must follow a stored call.
  // `INVALID(call)` checks a call directly and discards its value.
  Type CallChecker::checkInvalidBuiltin(ExpressionChecker& expressions,
                                        const ast::CallExpression& call) {
    const ast::Expression& operand = *call.arguments[0];
    TypeCheckSession::InvalidInputRules& rules = session().invalidInput;
    const auto fail = [&](SourceLocation location, const std::string& message) {
      throw CompileError(formatDiagnostic(location, DiagnosticStage::TypeCheck, message));
    };

    if (const auto* local = dynamic_cast<const ast::IdentifierExpression*>(&operand)) {
      scopes().lookup(local->name, local->location);
      // Return inference only needs the type.
      if (session().currentFunction != nullptr && rules.expectedCheck != &call) {
        fail(call.location, "'INVALID(" + local->name +
                                ")' is only allowed as the condition of the 'if' directly after '" +
                                local->name +
                                "' is assigned from a call that can return INVALID_INPUT");
      }
      rules.expectedCheck = nullptr;
      return Type::boolean();
    }

    const auto* checkedCall = dynamic_cast<const ast::CallExpression*>(&operand);
    if (checkedCall == nullptr || checkedCall->propagatesInvalidInput) {
      fail(operand.location,
           "INVALID(...) expects a local or a call that can return INVALID_INPUT");
    }

    // The enclosing statement may itself be waiting on an acknowledged call.
    const ast::CallExpression* outerCall = rules.acknowledgedCall;
    const bool outerResult = rules.acknowledgedCallCanReturnInvalidInput;
    rules.acknowledgedCall = checkedCall;
    rules.acknowledgedCallCanReturnInvalidInput = false;
    expressions.checkRvalue(operand);
    const bool canReturnInvalidInput = rules.acknowledgedCallCanReturnInvalidInput;
    rules.acknowledgedCall = outerCall;
    rules.acknowledgedCallCanReturnInvalidInput = outerResult;

    if (session().currentFunction != nullptr && !canReturnInvalidInput) {
      fail(operand.location, "'" + checkedCall->callee +
                                 "' cannot return INVALID_INPUT, so INVALID(...) has nothing to check");
    }
    return Type::boolean();
  }

  Type CallChecker::checkAssertBuiltin(ExpressionChecker& expressions,
                                       const ast::CallExpression& call,
                                       const BuiltinSignature& descriptor) {
    session().invalidInput.insideAssert = true;
    const Type result = checkDeclaredBuiltinArguments(expressions, call, descriptor);
    session().invalidInput.insideAssert = false;
    return result;
  }

  Type CallChecker::checkLenBuiltin(ExpressionChecker& expressions, const ast::CallExpression& call) {
    const Type actual = expressions.checkRvalue(*call.arguments[0]);
    if (actual == Type::str() || actual.kind() == TypeKind::Array)
      return Type::i32();

    throw CompileError(formatDiagnostic(call.arguments[0]->location, DiagnosticStage::TypeCheck,
                                        "len expects str or array, got " + actual.name()));
  }

  Type CallChecker::checkRtSizeofBuiltin(const ast::CallExpression& call) const {
    const Type witness = resolveWitnessType(call.location);
    if (!isScalarWitnessType(witness)) {
      throw CompileError(
          formatDiagnostic(call.location, DiagnosticStage::TypeCheck,
                           "__rt_sizeof requires a scalar element type, got " + witness.name()));
    }
    return Type::i32();
  }

  Type CallChecker::checkRtHashBuiltin(ExpressionChecker& expressions, const ast::CallExpression& call) {
    const Type witness = resolveWitnessType(call.location);
    if (!supportsOperation(witness, RequiredOperation::Hash)) {
      throw CompileError(formatDiagnostic(
          call.location, DiagnosticStage::TypeCheck,
          "__rt_hash requires a hashable key type (i32, bool, str), got " + witness.name()));
    }
    const Type value = expressions.checkRvalue(*call.arguments[0]);
    if (value != witness) {
      throw CompileError(
          formatDiagnostic(call.arguments[0]->location, DiagnosticStage::TypeCheck,
                           "__rt_hash expects " + witness.name() + ", got " + value.name()));
    }
    return Type::i32();
  }

  Type CallChecker::checkRtLoadBuiltin(ExpressionChecker& expressions, const ast::CallExpression& call,
                                       const BuiltinSignature& descriptor) {
    const Type pointer = expressions.checkRvalue(*call.arguments[0]);
    const Type index = expressions.checkRvalue(*call.arguments[1]);
    if (pointer != Type::rawPtr()) {
      throw CompileError(formatDiagnostic(
          call.arguments[0]->location, DiagnosticStage::TypeCheck,
          formatBuiltinPerArgumentMismatch(descriptor.name, TypeKind::RawPtr, pointer.name())));
    }
    if (index != Type::i32()) {
      throw CompileError(formatDiagnostic(
          call.arguments[1]->location, DiagnosticStage::TypeCheck,
          formatBuiltinPerArgumentMismatch(descriptor.name, TypeKind::I32, index.name())));
    }

    // Runtime load/store builtins use the enclosing specialization as their element witness.
    const Type witness = resolveWitnessType(call.location);
    if (!isScalarWitnessType(witness)) {
      throw CompileError(
          formatDiagnostic(call.location, DiagnosticStage::TypeCheck,
                           "__rt_load requires a scalar element type, got " + witness.name()));
    }
    return witness;
  }

  Type CallChecker::checkRtStoreBuiltin(ExpressionChecker& expressions, const ast::CallExpression& call,
                                        const BuiltinSignature& descriptor) {
    const Type pointer = expressions.checkRvalue(*call.arguments[0]);
    const Type index = expressions.checkRvalue(*call.arguments[1]);
    const Type value = expressions.checkRvalue(*call.arguments[2]);
    if (pointer != Type::rawPtr()) {
      throw CompileError(formatDiagnostic(
          call.arguments[0]->location, DiagnosticStage::TypeCheck,
          formatBuiltinPerArgumentMismatch(descriptor.name, TypeKind::RawPtr, pointer.name())));
    }
    if (index != Type::i32()) {
      throw CompileError(formatDiagnostic(
          call.arguments[1]->location, DiagnosticStage::TypeCheck,
          formatBuiltinPerArgumentMismatch(descriptor.name, TypeKind::I32, index.name())));
    }

    const Type witness = resolveWitnessType(call.location);
    if (!isScalarWitnessType(witness)) {
      throw CompileError(
          formatDiagnostic(call.location, DiagnosticStage::TypeCheck,
                           "__rt_store requires a scalar element type, got " + witness.name()));
    }
    if (value != witness) {
      throw CompileError(
          formatDiagnostic(call.arguments[2]->location, DiagnosticStage::TypeCheck,
                           "__rt_store expects " + witness.name() + ", got " + value.name()));
    }
    return Type::voidType();
  }

  Type CallChecker::checkRtDropBuiltin(ExpressionChecker& expressions, const ast::CallExpression& call,
                                       const BuiltinSignature& descriptor) {
    const Type pointer = expressions.checkRvalue(*call.arguments[0]);
    const Type index = expressions.checkRvalue(*call.arguments[1]);
    if (pointer != Type::rawPtr()) {
      throw CompileError(formatDiagnostic(
          call.arguments[0]->location, DiagnosticStage::TypeCheck,
          formatBuiltinPerArgumentMismatch(descriptor.name, TypeKind::RawPtr, pointer.name())));
    }
    if (index != Type::i32()) {
      throw CompileError(formatDiagnostic(
          call.arguments[1]->location, DiagnosticStage::TypeCheck,
          formatBuiltinPerArgumentMismatch(descriptor.name, TypeKind::I32, index.name())));
    }

    const Type witness = resolveWitnessType(call.location);
    if (!isScalarWitnessType(witness)) {
      throw CompileError(
          formatDiagnostic(call.location, DiagnosticStage::TypeCheck,
                           "__rt_drop requires a scalar element type, got " + witness.name()));
    }
    return Type::voidType();
  }

  Type CallChecker::checkAllArgumentsBuiltin(ExpressionChecker& expressions,
                                             const ast::CallExpression& call,
                                             const BuiltinSignature& descriptor) {
    const Type firstType = expressions.checkRvalue(*call.arguments[0]);
    const Type secondType = expressions.checkRvalue(*call.arguments[1]);
    const Type expected = builtinTypeFromKind(descriptor.parameters[0]);
    if (firstType != expected || secondType != expected) {
      throw CompileError(formatDiagnostic(
          call.location, DiagnosticStage::TypeCheck,
          formatBuiltinAllArgumentsMismatch(descriptor.name, descriptor.parameters[0],
                                            firstType.name(), secondType.name())));
    }
    return builtinTypeFromKind(descriptor.returnKind);
  }

  Type CallChecker::checkDeclaredBuiltinArguments(ExpressionChecker& expressions,
                                                  const ast::CallExpression& call,
                                                  const BuiltinSignature& descriptor) {
    for (std::size_t index{}; index < descriptor.arity; ++index) {
      const Type actual = expressions.checkRvalue(*call.arguments[index]);
      const TypeKind expectedKind = descriptor.parameters[index];
      if (expectedKind == TypeKind::TypeParam) {
        continue;
      }
      const Type expected = builtinTypeFromKind(expectedKind);
      if (actual != expected) {
        throw CompileError(
            formatDiagnostic(call.arguments[index]->location, DiagnosticStage::TypeCheck,
                             formatBuiltinPerArgumentMismatch(
                                 descriptor.name, descriptor.parameters[index], actual.name())));
      }
    }

    if (descriptor.returnKind == TypeKind::TypeParam) {
      return resolveWitnessType(call.location);
    }

    return builtinTypeFromKind(descriptor.returnKind);
  }

  const std::vector<Type>* CallChecker::enclosingFunctionSpecializationTypeArgs() const {
    const auto specialization = specializations().functionTypeArgs().find(session().currentFunctionName);
    if (specialization == specializations().functionTypeArgs().end()) {
      return nullptr;
    }
    return &specialization->second;
  }

  void CallChecker::seedMatchingTypeParamsFromCaller(
      std::unordered_map<std::string, Type>& bindings,
      const std::vector<ast::TypeParameter>& calleeTypeParams) const {
    const std::vector<Type>* callerTypeArgs = enclosingFunctionSpecializationTypeArgs();
    if (callerTypeArgs == nullptr) {
      return;
    }

    if (!isMangledName(session().currentFunctionName)) {
      return;
    }

    const std::string templateName(templateNameOf(session().currentFunctionName));
    const auto family = environment().genericFunctions.find(templateName);
    if (family == environment().genericFunctions.end() || family->second.empty()) {
      return;
    }

    const std::vector<ast::TypeParameter>& callerTypeParams =
        declarations_.genericFunctionAt(family->second.front()).typeParams;
    std::unordered_map<std::string, Type> callerBindings;
    for (std::size_t index{}; index < callerTypeParams.size() && index < callerTypeArgs->size();
         ++index) {
      callerBindings.emplace(callerTypeParams[index].name, (*callerTypeArgs)[index]);
    }

    for (const auto& calleeParam : calleeTypeParams) {
      if (bindings.contains(calleeParam.name)) {
        continue;
      }
      const auto callerBound = callerBindings.find(calleeParam.name);
      if (callerBound != callerBindings.end()) {
        bindings.emplace(calleeParam.name, callerBound->second);
      }
    }
  }

  Type CallChecker::resolveWitnessType(SourceLocation location) const {
    const auto specialization =
        specializations().functionTypeArgs().find(session().currentFunctionName);
    if (specialization == specializations().functionTypeArgs().end()) {
      throw CompileError(formatDiagnostic(location, DiagnosticStage::TypeCheck,
                                          "witness-polymorphic runtime builtin requires an "
                                          "enclosing generic specialization context"));
    }

    const std::optional<Type> witness = firstNonImplTagTypeArg(specialization->second);
    if (!witness) {
      throw CompileError(formatDiagnostic(location, DiagnosticStage::TypeCheck,
                                          "witness-polymorphic runtime builtin requires an "
                                          "enclosing generic specialization context"));
    }

    return *witness;
  }

  void CallChecker::seedUnboundTypeParamsFromCaller(
      std::unordered_map<std::string, Type>& bindings,
      const std::vector<ast::TypeParameter>& typeParams) const {
    const auto callerSpecialization =
        specializations().functionTypeArgs().find(session().currentFunctionName);
    if (callerSpecialization == specializations().functionTypeArgs().end()) {
      return;
    }

    std::vector<Type> callerValueTypeArgs;
    callerValueTypeArgs.reserve(callerSpecialization->second.size());
    for (const Type& typeArg : callerSpecialization->second) {
      if (typeArg.kind() != TypeKind::ImplTag) {
        callerValueTypeArgs.push_back(typeArg);
      }
    }

    std::size_t callerIndex{};
    for (const auto& typeParam : typeParams) {
      if (bindings.contains(typeParam.name)) {
        continue;
      }
      if (callerIndex >= callerValueTypeArgs.size()) {
        break;
      }
      bindings.emplace(typeParam.name, callerValueTypeArgs[callerIndex]);
      ++callerIndex;
    }
  }

  void CallChecker::seedUnboundTypeParamsFromExpectedType(
      std::unordered_map<std::string, Type>& bindings, const Type& returnType,
      const std::optional<Type>& expectedType, SourceLocation location) const {
    if (!expectedType) {
      return;
    }

    // Bound returns must be compared as specialized types; Sequence<T, I> does
    // not unify with the mangled Sequence$s.i32$tag.arr form by struct name.
    Substitution substitution(bindings.begin(), bindings.end());
    if (allTypeParamsSubstituted(returnType, substitution)) {
      const Type specializedReturn = substituteSpecializationType(returnType, substitution);
      if (!relations_.isAssignable(*expectedType, specializedReturn)) {
        throw CompileError(formatDiagnostic(location, DiagnosticStage::TypeCheck,
                                            "expected " + expectedType->name() + ", got " +
                                                specializedReturn.name()));
      }
      return;
    }

    relations_.unifyTypes(returnType, *expectedType, bindings, location);
  }

} // namespace noria
