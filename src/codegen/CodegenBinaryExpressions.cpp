#include "CodegenInternal.hpp"

#include "noria/Diagnostic.hpp"
#include "noria/SemanticTables.hpp"

#include <limits>
#include <optional>
#include <stdint.h>
#include <string>

namespace noria::codegen_detail {

  Value ExpressionEmitter::generateBinaryExpression(const ast::BinaryExpression& binary,
                                                    IREmitter& emitter,
                                                    FunctionCodegenContext& context,
                                                    const std::optional<Type>& expectedType) const {

    const BinaryOperatorInfo* info = binaryOperatorInfo(binary.op);
    if (info == nullptr) {
      throw CompileError("codegen: internal error: unknown binary operator");
    }

    if (info->shortCircuit) {
      return generateShortCircuitBinaryExpression(binary, emitter, context);
    }

    // Same operand order and hints as the type checker, so each literal gets the type it checked.
    const std::optional<Type> operandHint = integerOperandHint(*info, expectedType);
    Value left;
    Value right;
    if (rightOperandFirst(binary)) {
      right = generateRvalue(*binary.right, emitter, context, operandHint,
                             LLVMGenerator::OwnershipMode::Borrow);
      left = generateRvalue(*binary.left, emitter, context, integerPeerHint(right.type, operandHint),
                            LLVMGenerator::OwnershipMode::Borrow);
    } else {
      left = generateRvalue(*binary.left, emitter, context, operandHint,
                            LLVMGenerator::OwnershipMode::Borrow);
      right = generateRvalue(*binary.right, emitter, context,
                             integerPeerHint(left.type, operandHint),
                             LLVMGenerator::OwnershipMode::Borrow);
    }

    if (binary.op == ast::BinaryOperator::Add && left.type == Type::str() &&
        right.type == Type::str()) {
      return generateStringConcatExpression(left, right, emitter, context);
    }

    if (binary.op == ast::BinaryOperator::Add &&
        (left.type.kind() == TypeKind::Array || right.type.kind() == TypeKind::Array ||
         left.type.kind() == TypeKind::Struct || right.type.kind() == TypeKind::Struct)) {
      return generateCollectionAddExpression(left, right, emitter, context);
    }

    if (info->comparison) {
      const Value result = generateComparisonExpression(binary, left, right, emitter);
      ownership_.emitReleaseIfOwned(left, emitter, context);
      ownership_.emitReleaseIfOwned(right, emitter, context);
      return result;
    }

    const Value result = generateNumericBinaryExpression(binary, left, right, emitter, context);
    ownership_.emitReleaseIfOwned(left, emitter, context);
    ownership_.emitReleaseIfOwned(right, emitter, context);
    return result;
  }

  Value
  ExpressionEmitter::generateShortCircuitBinaryExpression(const ast::BinaryExpression& binary,
                                                          IREmitter& emitter,
                                                          FunctionCodegenContext& context) const {
    const Value left = generateRvalue(*binary.left, emitter, context);
    const uint32_t labelId = emitter.freshLabelId();
    const std::string shortCircuitLabel =
        (binary.op == ast::BinaryOperator::And ? "and.short" : "or.short") +
        std::to_string(labelId);
    const std::string rhsLabel =
        (binary.op == ast::BinaryOperator::And ? "and.rhs" : "or.rhs") + std::to_string(labelId);
    const std::string mergeLabel =
        (binary.op == ast::BinaryOperator::And ? "and.end" : "or.end") + std::to_string(labelId);
    const std::string shortCircuitValue = binary.op == ast::BinaryOperator::And ? "false" : "true";

    if (binary.op == ast::BinaryOperator::And)
      emitter.emitCondBranch(left.text, rhsLabel, shortCircuitLabel);
    else
      emitter.emitCondBranch(left.text, shortCircuitLabel, rhsLabel);

    emitter.emitLabel(shortCircuitLabel);
    emitter.emitBranch(mergeLabel);

    emitter.emitLabel(rhsLabel);
    const Value right = generateRvalue(*binary.right, emitter, context);
    const std::string rhsJoinLabel =
        (binary.op == ast::BinaryOperator::And ? "and.rhs.join" : "or.rhs.join") +
        std::to_string(labelId);
    emitter.emitBranch(rhsJoinLabel);
    emitter.emitLabel(rhsJoinLabel);
    emitter.emitBranch(mergeLabel);

    // The phi selects the skipped value from the short-circuit edge, or the RHS from its join.
    emitter.emitLabel(mergeLabel);
    const std::string result = emitter.freshTemp();
    emitter.line(result + " = phi i1 [ " + shortCircuitValue + ", %" + shortCircuitLabel +
                 " ], [ " + right.text + ", %" + rhsJoinLabel + " ]");
    return Value{result, Type::boolean()};
  }

  Value ExpressionEmitter::generateComparisonExpression(const ast::BinaryExpression& binary,
                                                        const Value& left, const Value& right,
                                                        IREmitter& emitter) const {
    const BinaryOperatorInfo* info = binaryOperatorInfo(binary.op);
    if (info == nullptr) {
      throw CompileError("codegen: internal error: unknown comparison operator");
    }

    const std::string result = emitter.freshTemp();
    if (left.type == Type::f64() && right.type == Type::f64()) {
      emitter.line(result + " = fcmp " + std::string(info->LLVMFloatPredicate) + " double " +
                   left.text + ", " + right.text);
      return Value{result, Type::boolean()};
    }

    if (left.type == Type::str() && right.type == Type::str()) {
      const std::string compared = emitter.freshTemp();
      emitter.line(compared + " = call i32 @strcmp(ptr " + left.text + ", ptr " + right.text + ")");
      emitter.line(result + " = icmp " + std::string(info->LLVMIntegerPredicate) + " i32 " +
                   compared + ", 0");
      return Value{result, Type::boolean()};
    }

    // Integers and bool. Only unsigned integers compare differently.
    const std::string_view predicate = isUnsignedIntegerType(left.type)
                                           ? info->LLVMUnsignedIntegerPredicate
                                           : info->LLVMIntegerPredicate;
    emitter.line(result + " = icmp " + std::string(predicate) + " " + LLVMType(left.type) + " " +
                 left.text + ", " + right.text);
    return Value{result, Type::boolean()};
  }

  Value ExpressionEmitter::generateNumericBinaryExpression(const ast::BinaryExpression& binary,
                                                           const Value& left, const Value& right,
                                                           IREmitter& emitter,
                                                           FunctionCodegenContext& context) const {
    const BinaryOperatorInfo* info = binaryOperatorInfo(binary.op);
    if (info == nullptr) {
      throw CompileError("codegen: internal error: unknown numeric operator");
    }

    const std::string result = emitter.freshTemp();
    if (left.type == Type::f64() && right.type == Type::f64()) {
      emitter.line(result + " = " + std::string(info->LLVMFloatInstruction) + " double " +
                   left.text + ", " + right.text);
      return Value{result, Type::f64()};
    }

    const IntegerTypeInfo* integer = integerTypeInfo(left.type);
    if (integer == nullptr) {
      throw CompileError("codegen: internal error: numeric operator on " + left.type.name());
    }
    const std::string integerType = LLVMType(left.type);

    if (info->integerSafetyRule == IntegerSafetyRule::DivisionOrRemainder) {
      const bool division = binary.op == ast::BinaryOperator::Divide;
      const std::string operation = division ? "division" : "remainder";
      const std::string divisorNonZero = emitter.freshTemp();
      emitter.line(divisorNonZero + " = icmp ne " + integerType + " " + right.text + ", 0");
      memory_.emitTrapUnless(divisorNonZero, "integer.divisor", emitter, context,
                             "integer " + operation + " by zero\n");

      // Only a signed MIN / -1 overflows: the quotient is one past the maximum.
      if (integer->isSigned) {
        const std::string minimum = "-" + std::to_string(integerMaxValue(*integer) + 1);
        const std::string leftIsMin = emitter.freshTemp();
        emitter.line(leftIsMin + " = icmp eq " + integerType + " " + left.text + ", " + minimum);
        const std::string rightIsNegativeOne = emitter.freshTemp();
        emitter.line(rightIsNegativeOne + " = icmp eq " + integerType + " " + right.text +
                     ", -1");
        const std::string overflows = emitter.freshTemp();
        emitter.line(overflows + " = and i1 " + leftIsMin + ", " + rightIsNegativeOne);
        const std::string noOverflow = emitter.freshTemp();
        emitter.line(noOverflow + " = xor i1 " + overflows + ", true");
        memory_.emitTrapUnless(noOverflow, "integer.overflow", emitter, context,
                               "integer " + operation + " overflow\n");
      }
    } else if (info->integerSafetyRule == IntegerSafetyRule::ShiftCount) {
      // Unsigned compare, so a negative signed count is out of range too.
      const std::string bitWidth = std::to_string(integer->bitWidth);
      const std::string countInRange = emitter.freshTemp();
      emitter.line(countInRange + " = icmp ult " + integerType + " " + right.text + ", " +
                   bitWidth);
      memory_.emitTrapUnless(countInRange, "integer.shift", emitter, context,
                             "integer shift count out of range (expected 0.." +
                                 std::to_string(integer->bitWidth - 1) + ")\n");
    }

    const std::string_view instruction = integer->isSigned ? info->LLVMIntegerInstruction
                                                           : info->LLVMUnsignedIntegerInstruction;
    emitter.line(result + " = " + std::string(instruction) + " " + integerType + " " + left.text +
                 ", " + right.text);
    return Value{result, left.type};
  }

} // namespace noria::codegen_detail
