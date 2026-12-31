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
#include <stdint.h>
#include <unordered_map>
#include <unordered_set>

namespace noria {

  using namespace typecheck_detail;

  ExpressionChecker::ExpressionChecker(TypeCheckContext& context, TypeRelations& relations,
                                       DeclarationChecker& declarations, CallChecker& calls,
                                       StructChecker& structs)
      : TypeCheckComponent(context), relations_(relations), declarations_(declarations), calls_(calls),
        structs_(structs) {}

  ExpressionChecker::ExpressionVisitor::ExpressionVisitor(ExpressionChecker& state,
                                                    std::optional<Type> expectedType)
      : ExpressionOnlyVisitor("typecheck"), state_(state),
        expectedType_(std::move(expectedType)) {}

  void ExpressionChecker::ExpressionVisitor::visit(const ast::IntegerLiteral& integer) {
    Type type = integerLiteralType(expectedType_);
    if (!integerLiteralFits(integer, *integerTypeInfo(type))) {
      throw CompileError(formatDiagnostic(integer.location, DiagnosticStage::TypeCheck,
                                          "integer literal out of " + type.name() + " range"));
    }
    result_ = std::move(type);
  }

  void ExpressionChecker::ExpressionVisitor::visit(const ast::FloatLiteral&) {
    result_ = Type::f64();
  }

  void ExpressionChecker::ExpressionVisitor::visit(const ast::StringLiteral&) {
    result_ = Type::str();
  }

  void ExpressionChecker::ExpressionVisitor::visit(const ast::BoolLiteral&) {
    result_ = Type::boolean();
  }

  void ExpressionChecker::ExpressionVisitor::visit(const ast::IdentifierExpression& identifier) {
    result_ = state_.lookupLocal(identifier.name, identifier.location);
  }

  void ExpressionChecker::ExpressionVisitor::visit(const ast::BinaryExpression& binary) {
    const BinaryOperatorInfo* info = binaryOperatorInfo(binary.op);
    if (info == nullptr) {
      throw CompileError("typecheck: internal error: unknown binary operator");
    }

    // Codegen uses the same order and hints, so each literal gets the type checked here.
    const std::optional<Type> operandHint = integerOperandHint(*info, expectedType_);
    Type left;
    Type right;
    if (rightOperandFirst(binary)) {
      right = state_.checkRvalue(*binary.right, operandHint);
      left = state_.checkRvalue(*binary.left, integerPeerHint(right, operandHint));
    } else {
      left = state_.checkRvalue(*binary.left, operandHint);
      right = state_.checkRvalue(*binary.right, integerPeerHint(left, operandHint));
    }
    result_ = state_.checkBinaryExpression(binary, left, right);
  }

  Type ExpressionChecker::checkBinaryExpression(const ast::BinaryExpression& binary, const Type& left,
                                          const Type& right) const {
    if (left.kind() == TypeKind::RawPtr || right.kind() == TypeKind::RawPtr) {
      throw CompileError(formatDiagnostic(binary.location, DiagnosticStage::TypeCheck,
                                          "invalid operation on __rt_ptr"));
    }

    using BinaryCheck =
        Type (ExpressionChecker::*)(const ast::BinaryExpression&, const Type&, const Type&) const;
    static const std::unordered_map<BinaryTypeCheckRule, BinaryCheck, EnumHash<BinaryTypeCheckRule>>
        checks = {
            {BinaryTypeCheckRule::Logical, &ExpressionChecker::checkLogicalBinaryExpression},
            {BinaryTypeCheckRule::Numeric, &ExpressionChecker::checkAdditiveBinaryExpression},
            {BinaryTypeCheckRule::Integer, &ExpressionChecker::checkIntegerBinaryExpression},
            {BinaryTypeCheckRule::OrderedComparison,
             &ExpressionChecker::checkOrderedComparisonExpression},
            {BinaryTypeCheckRule::Equality, &ExpressionChecker::checkEqualityExpression},
        };

    const BinaryOperatorInfo* info = binaryOperatorInfo(binary.op);
    if (info == nullptr) {
      throw CompileError("typecheck: internal error: unknown binary operator");
    }

    const auto check = checks.find(info->typeCheckRule);
    if (check == checks.end()) {
      throw CompileError("typecheck: internal error: unknown binary type-check rule");
    }

    const Type result = (this->*check->second)(binary, left, right);
    rejectStaticallyInvalidIntegerOperation(binary, result);
    return result;
  }

  void ExpressionChecker::rejectStaticallyInvalidIntegerOperation(const ast::BinaryExpression& binary,
                                                            const Type& result) const {
    const IntegerTypeInfo* integer = integerTypeInfo(result);
    if (integer == nullptr) {
      return;
    }

    const BinaryOperatorInfo* info = binaryOperatorInfo(binary.op);
    if (info == nullptr) {
      throw CompileError("typecheck: internal error: unknown binary operator");
    }

    const auto* right = dynamic_cast<const ast::IntegerLiteral*>(binary.right.get());
    if (right == nullptr || info->integerSafetyRule == IntegerSafetyRule::None) {
      return;
    }

    if (info->integerSafetyRule == IntegerSafetyRule::ShiftCount) {
      if (right->negative || right->magnitude >= integer->bitWidth) {
        throw CompileError(formatDiagnostic(
            binary.location, DiagnosticStage::TypeCheck,
            "integer shift count out of range (expected 0.." +
                std::to_string(integer->bitWidth - 1) + ")"));
      }
      return;
    }

    if (right->magnitude == 0) {
      const std::string message = binary.op == ast::BinaryOperator::Divide
                                      ? "integer division by zero"
                                      : "integer remainder by zero";
      throw CompileError(formatDiagnostic(binary.location, DiagnosticStage::TypeCheck, message));
    }

    // Only a signed MIN / -1 overflows.
    const auto* left = dynamic_cast<const ast::IntegerLiteral*>(binary.left.get());
    if (!integer->isSigned || left == nullptr || !left->negative ||
        left->magnitude != integerMaxValue(*integer) + 1 || !right->negative ||
        right->magnitude != 1) {
      return;
    }

    const std::string message = binary.op == ast::BinaryOperator::Divide
                                    ? "integer division overflow"
                                    : "integer remainder overflow";
    throw CompileError(formatDiagnostic(binary.location, DiagnosticStage::TypeCheck, message));
  }

  Type ExpressionChecker::checkLogicalBinaryExpression(const ast::BinaryExpression& binary,
                                                 const Type& left, const Type& right) const {
    if (left != Type::boolean() || right != Type::boolean()) {
      throw CompileError(formatDiagnostic(binary.location, DiagnosticStage::TypeCheck,
                                          "logical operator requires bool operands, got " +
                                              left.name() + " and " + right.name()));
    }
    return Type::boolean();
  }

  Type ExpressionChecker::checkAdditiveBinaryExpression(const ast::BinaryExpression& binary,
                                                  const Type& left, const Type& right) const {
    if (binary.op == ast::BinaryOperator::Add && left == Type::str() && right == Type::str()) {
      return Type::str();
    }
    if (binary.op == ast::BinaryOperator::Add && (left == Type::str() || right == Type::str())) {
      throw CompileError(formatDiagnostic(binary.location, DiagnosticStage::TypeCheck,
                                          "string concatenation requires str operands, got " +
                                              left.name() + " and " + right.name()));
    }
    if (binary.op == ast::BinaryOperator::Add &&
        (left.kind() == TypeKind::Array || right.kind() == TypeKind::Array)) {
      if (left.kind() != TypeKind::Array || right.kind() != TypeKind::Array || left != right) {
        throw CompileError(formatDiagnostic(binary.location, DiagnosticStage::TypeCheck,
                                            "collection addition requires matching array types, got " +
                                                left.name() + " and " + right.name()));
      }
      if (!supportsCollectionAddition(left.elementType())) {
        throw CompileError(formatDiagnostic(binary.location, DiagnosticStage::TypeCheck,
                                            "collection addition requires addable array elements, got " +
                                                left.elementType().name()));
      }
      return left;
    }

    const std::optional<Type> leftSequenceElement = sequenceElementType(left);
    const std::optional<Type> rightSequenceElement = sequenceElementType(right);
    if (binary.op == ast::BinaryOperator::Add && (leftSequenceElement || rightSequenceElement)) {
      if (!leftSequenceElement || !rightSequenceElement || left != right) {
        throw CompileError(formatDiagnostic(
            binary.location, DiagnosticStage::TypeCheck,
            "collection addition requires matching Sequence operands, got " + left.name() +
                " and " + right.name()));
      }
      if (!supportsCollectionAddition(*leftSequenceElement)) {
        throw CompileError(formatDiagnostic(binary.location, DiagnosticStage::TypeCheck,
                                            "collection addition requires addable Sequence elements, got " +
                                                leftSequenceElement->name()));
      }
      return left;
    }
    if (left == Type::f64() && right == Type::f64()) {
      return Type::f64();
    }
    if (left == right && isIntegerType(left)) {
      return left;
    }
    throw CompileError(
        formatDiagnostic(binary.location, DiagnosticStage::TypeCheck,
                         "arithmetic operator requires matching numeric operands, got " +
                             left.name() + " and " + right.name()));
  }

  std::optional<Type> ExpressionChecker::sequenceElementType(const Type& type) const {
    if (type.kind() != TypeKind::Struct) {
      return std::nullopt;
    }

    std::string structName = type.structName();
    std::vector<Type> typeArgs = type.typeArguments();
    if (typeArgs.empty()) {
      const auto specialization = specializations().structTypeArgs().find(structName);
      if (specialization == specializations().structTypeArgs().end()) {
        return std::nullopt;
      }
      if (!isMangledName(structName)) {
        return std::nullopt;
      }
      structName = std::string(templateNameOf(structName));
      typeArgs = specialization->second;
    }

    if (standardContainerKindFromStructName(structName) != StandardContainer::Sequence ||
        typeArgs.size() != 2 || typeArgs[1].kind() != TypeKind::ImplTag) {
      return std::nullopt;
    }

    const auto origin = environment().symbolOrigins.structs.find(type.structName());
    if (origin == environment().symbolOrigins.structs.end() || origin->second != "std::sequence") {
      return std::nullopt;
    }
    return typeArgs.front();
  }

  bool ExpressionChecker::supportsCollectionAddition(const Type& type) const {
    if (isIntegerType(type) || type == Type::f64() || type == Type::str()) {
      return true;
    }
    return type.kind() == TypeKind::Array && supportsCollectionAddition(type.elementType());
  }

  Type ExpressionChecker::checkIntegerBinaryExpression(const ast::BinaryExpression& binary,
                                                 const Type& left, const Type& right) const {
    if (left != right || !isIntegerType(left)) {
      throw CompileError(formatDiagnostic(binary.location, DiagnosticStage::TypeCheck,
                                          "integer operator requires matching integer operands, "
                                          "got " +
                                              left.name() + " and " + right.name()));
    }
    return left;
  }

  Type ExpressionChecker::checkOrderedComparisonExpression(const ast::BinaryExpression& binary,
                                                     const Type& left, const Type& right) const {
    if (left == right && (isIntegerType(left) || left == Type::f64())) {
      return Type::boolean();
    }
    throw CompileError(formatDiagnostic(binary.location, DiagnosticStage::TypeCheck,
                                        "ordered comparison requires matching numeric operands, "
                                        "got " +
                                            left.name() + " and " + right.name()));
  }

  Type ExpressionChecker::checkEqualityExpression(const ast::BinaryExpression& binary, const Type& left,
                                            const Type& right) const {
    if (left == right && (isIntegerType(left) || left == Type::f64() ||
                          left == Type::boolean() || left == Type::str())) {
      return Type::boolean();
    }
    throw CompileError(formatDiagnostic(binary.location, DiagnosticStage::TypeCheck,
                                        "equality requires matching integer, f64, bool, or str "
                                        "operands, got " +
                                            left.name() + " and " + right.name()));
  }

  void ExpressionChecker::ExpressionVisitor::visit(const ast::UnaryExpression& unary) {
    const UnaryOperatorInfo* info = unaryOperatorInfo(unary.op);
    if (info == nullptr) {
      throw CompileError("typecheck: internal error: unknown unary operator");
    }
    const Type operandType =
        state_.checkRvalue(*unary.operand, integerOperandHint(*info, expectedType_));
    result_ = state_.checkUnaryExpression(unary, operandType);
  }

  Type ExpressionChecker::checkUnaryExpression(const ast::UnaryExpression& unary,
                                         const Type& operandType) const {
    using UnaryCheck = Type (ExpressionChecker::*)(const ast::UnaryExpression&, const Type&) const;
    static const std::unordered_map<UnaryTypeCheckRule, UnaryCheck, EnumHash<UnaryTypeCheckRule>>
        checks = {
            {UnaryTypeCheckRule::Numeric, &ExpressionChecker::checkNumericUnaryExpression},
            {UnaryTypeCheckRule::Boolean, &ExpressionChecker::checkBooleanUnaryExpression},
            {UnaryTypeCheckRule::Integer, &ExpressionChecker::checkIntegerUnaryExpression},
        };

    const UnaryOperatorInfo* info = unaryOperatorInfo(unary.op);
    if (info == nullptr) {
      throw CompileError("typecheck: internal error: unknown unary operator");
    }

    const auto check = checks.find(info->typeCheckRule);
    if (check == checks.end()) {
      throw CompileError("typecheck: internal error: unknown unary type-check rule");
    }

    return (this->*check->second)(unary, operandType);
  }

  Type ExpressionChecker::checkNumericUnaryExpression(const ast::UnaryExpression& unary,
                                                const Type& operandType) const {
    if (operandType == Type::i32() || operandType == Type::f64()) {
      return operandType;
    }

    if (isUnsignedIntegerType(operandType)) {
      throw CompileError(
          formatDiagnostic(unary.location, DiagnosticStage::TypeCheck,
                           "unary negation requires a signed operand, got " + operandType.name()));
    }

    throw CompileError(
        formatDiagnostic(unary.location, DiagnosticStage::TypeCheck,
                         "unary negation requires numeric operand, got " + operandType.name()));
  }

  Type ExpressionChecker::checkBooleanUnaryExpression(const ast::UnaryExpression& unary,
                                                const Type& operandType) const {
    if (operandType == Type::boolean()) {
      return Type::boolean();
    }

    throw CompileError(
        formatDiagnostic(unary.location, DiagnosticStage::TypeCheck,
                         "logical not requires bool operand, got " + operandType.name()));
  }

  Type ExpressionChecker::checkIntegerUnaryExpression(const ast::UnaryExpression& unary,
                                                const Type& operandType) const {
    if (isIntegerType(operandType)) {
      return operandType;
    }

    throw CompileError(
        formatDiagnostic(unary.location, DiagnosticStage::TypeCheck,
                         "unary operator requires an integer operand, got " + operandType.name()));
  }

  void ExpressionChecker::ExpressionVisitor::visit(const ast::CastExpression& castExpression) {
    const Type sourceType =
        state_.checkRvalue(*castExpression.expression, castOperandHint(castExpression));
    const bool allowInternal = state_.isStdlibContext();
    state_.requireKnownType(castExpression.targetType, castExpression.location, nullptr, false,
                              allowInternal);
    const Type targetType = castExpression.targetType;

    if (sourceType.kind() == TypeKind::RawPtr || targetType.kind() == TypeKind::RawPtr) {
      throw CompileError(formatDiagnostic(castExpression.location, DiagnosticStage::TypeCheck,
                                          "cannot cast to or from __rt_ptr"));
    }

    if (sourceType == targetType) {
      result_ = targetType;
      return;
    }

    // An integer converts to any integer type, f64 or bool, and back. Codegen traps when the
    // value does not fit the target.
    const bool sourceIsInteger = isIntegerType(sourceType);
    const bool targetIsInteger = isIntegerType(targetType);
    const bool convertible = sourceIsInteger ? targetIsInteger || targetType == Type::f64() ||
                                                   targetType == Type::boolean()
                                             : targetIsInteger && (sourceType == Type::f64() ||
                                                                   sourceType == Type::boolean());
    if (convertible) {
      result_ = targetType;
      return;
    }

    throw CompileError(
        formatDiagnostic(castExpression.location, DiagnosticStage::TypeCheck,
                         "cannot cast " + sourceType.name() + " to " + targetType.name()));
  }

  void ExpressionChecker::ExpressionVisitor::visit(const ast::ArrayLiteral& literal) {
    std::optional<Type> expectedElementType;
    if (expectedType_ && expectedType_->kind() == TypeKind::Array &&
        !containsUnboundTypeParam(expectedType_->elementType())) {
      expectedElementType = expectedType_->elementType();
    }

    if (literal.elements.empty()) {
      if (expectedType_ && expectedType_->kind() == TypeKind::Array &&
          !containsUnboundTypeParam(*expectedType_)) {
        rejectStructArrayElement(expectedType_->elementType(), literal.location);
        result_ = *expectedType_;
        return;
      }
      throw CompileError(formatDiagnostic(literal.location, DiagnosticStage::TypeCheck,
                                          "cannot infer element type of empty array literal"));
    }

    const Type elementType = state_.checkRvalue(*literal.elements[0], expectedElementType);
    for (std::size_t index = 1; index < literal.elements.size(); ++index) {
      const Type actual = state_.checkRvalue(*literal.elements[index], expectedElementType);
      if (actual != elementType) {
        std::ostringstream out;
        out << "array literal element " << (index + 1) << " has type " << actual.name()
            << ", expected " << elementType.name();
        throw CompileError(formatDiagnostic(literal.elements[index]->location,
                                            DiagnosticStage::TypeCheck, out.str()));
      }
    }

    rejectStructArrayElement(elementType, literal.location);
    result_ = Type::array(elementType);
  }

  void ExpressionChecker::ExpressionVisitor::visit(const ast::IndexExpression& index) {
    const Type baseType = state_.checkRvalue(*index.base);
    const Type canonical = state_.canonicalStructType(baseType);
    const std::optional<StandardContainer> container = state_.standardContainerFor(canonical);
    const Type indexType = state_.checkRvalue(
        *index.index, container ? containerKeyHint(*container, canonical) : std::nullopt);

    if (baseType.kind() == TypeKind::Array) {
      if (indexType != Type::i32()) {
        throw CompileError(formatDiagnostic(index.index->location, DiagnosticStage::TypeCheck,
                                            "index requires i32 index, got " + indexType.name()));
      }
      result_ = baseType.elementType();
      return;
    }

    if (baseType == Type::str()) {
      if (indexType != Type::i32()) {
        throw CompileError(formatDiagnostic(index.index->location, DiagnosticStage::TypeCheck,
                                            "index requires i32 index, got " + indexType.name()));
      }
      result_ = Type::i32();
      return;
    }

    if (container) {
      const auto requireIndexType = [&](const Type& expected, std::string_view name) {
        if (!state_.isAssignable(expected, indexType)) {
          throw CompileError(formatDiagnostic(index.index->location, DiagnosticStage::TypeCheck,
                                              std::string(name) + " index expects " +
                                                  expected.name() + ", got " + indexType.name()));
        }
      };

      switch (*container) {
      case StandardContainer::Sequence:
        requireIndexType(Type::i32(), "sequence");
        state_.recordImplicitContainerOperation(*container, ContainerOperation::Get,
                                                  canonical.typeArguments(), index.location);
        index.standardContainer = std::make_pair(*container, canonical);
        result_ = canonical.typeArguments()[0];
        return;
      case StandardContainer::Dictionary:
        requireIndexType(canonical.typeArguments()[0], "dictionary");
        state_.recordImplicitContainerOperation(*container, ContainerOperation::Contains,
                                                  canonical.typeArguments(), index.location);
        state_.recordImplicitContainerOperation(*container, ContainerOperation::Get,
                                                  canonical.typeArguments(), index.location);
        state_.recordImplicitContainerOperation(*container, ContainerOperation::Insert,
                                                  canonical.typeArguments(), index.location);
        state_.requireDefaultInitializable(canonical.typeArguments()[1], index.location);
        index.standardContainer = std::make_pair(*container, canonical);
        result_ = canonical.typeArguments()[1];
        return;
      case StandardContainer::Set:
        requireIndexType(canonical.typeArguments()[0], "set");
        state_.recordImplicitContainerOperation(*container, ContainerOperation::Contains,
                                                  canonical.typeArguments(), index.location);
        index.standardContainer = std::make_pair(*container, canonical);
        result_ = Type::boolean();
        return;
      }
    }

    throw CompileError(
        formatDiagnostic(index.base->location, DiagnosticStage::TypeCheck,
                         "index requires str, array, Sequence, Dictionary, or Set base, got " +
                             baseType.name()));
  }

  void ExpressionChecker::ExpressionVisitor::visit(const ast::FieldAccessExpression& access) {
    const Type baseType = state_.checkRvalue(*access.base);
    if (baseType.kind() != TypeKind::Struct) {
      throw CompileError(
          formatDiagnostic(access.base->location, DiagnosticStage::TypeCheck,
                           "field access requires struct base, got " + baseType.name()));
    }

    const StructInfo structInfo = state_.resolveStructInfo(baseType, access.location);
    const auto fieldIndex = structInfo.fieldIndex.find(access.fieldName);
    if (fieldIndex == structInfo.fieldIndex.end()) {
      throw CompileError(formatDiagnostic(access.location, DiagnosticStage::TypeCheck,
                                          "struct '" + baseType.structName() + "' has no field '" +
                                              access.fieldName + "'"));
    }

    const StructFieldInfo& fieldInfo = structInfo.fields[fieldIndex->second];
    state_.requireFieldVisible(baseType.structName(), fieldInfo, access.location);

    result_ = fieldInfo.type;
  }

} // namespace noria
