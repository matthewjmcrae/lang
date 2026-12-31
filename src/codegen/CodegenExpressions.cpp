#include "CodegenInternal.hpp"

#include "noria/Builtins.hpp"
#include "noria/Diagnostic.hpp"
#include "noria/Monomorphize.hpp"
#include "noria/Runtime.hpp"
#include "noria/SemanticTables.hpp"

#include "CodegenSupport.hpp"
#include <array>
#include <charconv>
#include <cmath>
#include <limits>
#include <sstream>
#include <stdint.h>
#include <string_view>
#include <system_error>
#include <unordered_map>
#include <utility>

namespace noria::codegen_detail {

  ExpressionEmitter::ExpressionVisitor::ExpressionVisitor(const ExpressionEmitter& state,
                                                          IREmitter& emitter,
                                                          FunctionCodegenContext& context,
                                                          std::optional<Type> expectedType,
                                                          LLVMGenerator::OwnershipMode ownership)
      : ExpressionOnlyVisitor("codegen"), state_(state), emitter_(emitter), context_(context),
        expectedType_(std::move(expectedType)), ownership_(ownership) {}

  void ExpressionEmitter::ExpressionVisitor::visit(const ast::IntegerLiteral& integer) {
    result_ = Value{integer.decimalText(), integerLiteralType(expectedType_)};
  }

  void ExpressionEmitter::ExpressionVisitor::visit(const ast::FloatLiteral& floating) {
    result_ = Value{formatLLVMFloatLiteral(floating.value), Type::f64()};
  }

  void ExpressionEmitter::ExpressionVisitor::visit(const ast::StringLiteral& stringLiteral) {
    result_ = state_.generateStringLiteral(stringLiteral, emitter_, context_);
  }

  void ExpressionEmitter::ExpressionVisitor::visit(const ast::BoolLiteral& boolean) {
    result_ = Value{boolean.value ? "true" : "false", Type::boolean()};
  }

  void ExpressionEmitter::ExpressionVisitor::visit(const ast::UnaryExpression& unary) {
    const UnaryOperatorInfo* info = unaryOperatorInfo(unary.op);
    if (info == nullptr) {
      throw CompileError("codegen: internal error: unknown unary operator");
    }
    const Value operand = state_.generateRvalue(*unary.operand, emitter_, context_,
                                                integerOperandHint(*info, expectedType_));
    const std::string result = emitter_.freshTemp();

    if (info->codegenRule == UnaryCodegenRule::Negate) {
      if (operand.type == Type::f64()) {
        emitter_.line(result + " = fneg double " + operand.text);
        result_ = Value{result, Type::f64()};
        return;
      }
      emitter_.line(result + " = sub " + LLVMType(operand.type) + " 0, " + operand.text);
      result_ = Value{result, operand.type};
      return;
    }

    if (info->codegenRule == UnaryCodegenRule::LogicalNot) {
      emitter_.line(result + " = xor i1 " + operand.text + ", true");
      result_ = Value{result, Type::boolean()};
      return;
    }

    if (info->codegenRule == UnaryCodegenRule::BitNot) {
      emitter_.line(result + " = xor " + LLVMType(operand.type) + " " + operand.text + ", -1");
      result_ = Value{result, operand.type};
      return;
    }

    throw CompileError("codegen: internal error: unknown unary codegen rule");
  }

  void ExpressionEmitter::ExpressionVisitor::visit(const ast::CastExpression& castExpression) {
    result_ = state_.generateCastExpression(castExpression, emitter_, context_);
  }

  void ExpressionEmitter::ExpressionVisitor::visit(const ast::BinaryExpression& binary) {
    result_ = state_.generateBinaryExpression(binary, emitter_, context_, expectedType_);
  }

  void ExpressionEmitter::ExpressionVisitor::visit(const ast::IdentifierExpression& identifier) {
    const LocalBinding& local = context_.lookupLocal(identifier.name);

    const std::string result = emitter_.freshTemp();
    emitter_.emitLoad(local.type, local.slot, result);
    Value loaded{result, local.type, false};
    if (ownership_ == LLVMGenerator::OwnershipMode::Own &&
        state_.ownership_.typeNeedsDrop(local.type, context_)) {
      result_ = state_.ownership_.emitCloneValue(loaded, emitter_, context_);
      return;
    }
    result_ = loaded;
  }

  void ExpressionEmitter::ExpressionVisitor::visit(const ast::CallExpression& call) {
    if (auto builtin = state_.builtins_.tryGenerateBuiltinCall(call, emitter_, context_, state_)) {
      result_ = *builtin;
      return;
    }

    const auto function = context_.module.functions.find(call.callee);
    if (function == context_.module.functions.end())
      throw CompileError("codegen: unknown function '" + call.callee + "'");

    std::vector<Value> arguments;
    arguments.reserve(call.arguments.size());

    for (std::size_t index{}; index < call.arguments.size(); ++index) {
      const Type expectedType = function->second.parameterTypes[index];
      arguments.push_back(state_.generateRvalue(*call.arguments[index], emitter_, context_,
                                                expectedType,
                                                LLVMGenerator::OwnershipMode::Borrow));
    }

    const bool returnsVoid = function->second.returnType == Type::voidType();
    const std::string result =
        emitCall(emitter_, call.callee, function->second.returnType, arguments);

    for (const Value& argument : arguments) {
      state_.ownership_.emitReleaseIfOwned(argument, emitter_, context_);
    }

    if (returnsVoid) {
      result_ = Value{"", Type::voidType()};
      return;
    }

    Value returnValue{result, function->second.returnType, false};
    if (state_.ownership_.typeNeedsDrop(function->second.returnType, context_)) {
      returnValue.owned = true;
    }
    result_ = returnValue;
  }

  void ExpressionEmitter::ExpressionVisitor::visit(const ast::ArrayLiteral& literal) {
    result_ = state_.generateArrayLiteral(literal, emitter_, context_, expectedType_);
  }

  void ExpressionEmitter::ExpressionVisitor::visit(const ast::IndexExpression& index) {
    result_ = state_.generateIndexExpression(index, emitter_, context_, ownership_);
  }

  void ExpressionEmitter::ExpressionVisitor::visit(const ast::StructLiteral& literal) {
    result_ = state_.structs_.generateStructLiteral(state_, state_.ownership_, literal, emitter_,
                                                    context_);
  }

  void ExpressionEmitter::ExpressionVisitor::visit(const ast::FieldAccessExpression& access) {
    result_ = state_.structs_.generateFieldAccess(state_, state_.ownership_, access, emitter_,
                                                  context_, ownership_);
  }

  Value ExpressionEmitter::generateStringLiteral(const ast::StringLiteral& literal,
                                                 IREmitter& emitter,
                                                 FunctionCodegenContext& context) const {
    return Value{memory_.emitCStringPointer(literal.value, emitter, context), Type::str(), false};
  }

  Value ExpressionEmitter::generateArrayLiteral(const ast::ArrayLiteral& literal,
                                                IREmitter& emitter, FunctionCodegenContext& context,
                                                const std::optional<Type>& expectedType) const {
    std::optional<Type> expectedElementType;
    if (expectedType && expectedType->kind() == TypeKind::Array) {
      expectedElementType = expectedType->elementType();
    }

    std::vector<Value> elements;
    elements.reserve(literal.elements.size());

    for (const auto& element : literal.elements) {
      elements.push_back(generateRvalue(*element, emitter, context, expectedElementType));
    }

    if (elements.empty()) {
      if (!expectedElementType) {
        throw CompileError("codegen: empty array literal missing expected array type");
      }
      return module().emitDefaultValue(Type::array(*expectedElementType), emitter, context);
    }

    const Type elementType = elements.front().type;
    const Type arrayType = Type::array(elementType);
    const std::size_t count = elements.size();
    const std::size_t totalBytes = 8 + count * elementSizeInBytes(elementType);

    const std::string base =
        memory_.emitCheckedMalloc(std::to_string(totalBytes), emitter, context);
    emitter.line("store i64 " + std::to_string(count) + ", ptr " + base);

    const std::string elems = emitter.freshTemp();
    emitter.line(elems + " = getelementptr inbounds i8, ptr " + base + ", i64 8");

    for (std::size_t index{}; index < count; ++index) {
      const Value indexValue{std::to_string(index), Type::i32()};
      const std::string slot = memory_.emitRawBufferElementPointer(
          Value{elems, Type::rawPtr()}, indexValue, elementType, emitter);
      memory_.emitBufferStore(elementType, elements[index].text, slot, emitter);
    }

    return Value{base, arrayType, true};
  }

  Value ExpressionEmitter::generateIndexExpression(const ast::IndexExpression& index,
                                                   IREmitter& emitter,
                                                   FunctionCodegenContext& context,
                                                   LLVMGenerator::OwnershipMode ownership) const {
    const Value base = generateRvalue(*index.base, emitter, context, std::nullopt,
                                      LLVMGenerator::OwnershipMode::Borrow);
    const Value indexValue =
        generateRvalue(*index.index, emitter, context, containerKeyHint(index));

    if (index.standardContainer) {
      const StandardContainer container = index.standardContainer->first;
      const std::vector<Type>& typeArgs = index.standardContainer->second.typeArguments();
      if (container == StandardContainer::Sequence) {
        return emitStandardContainerCall(container, ContainerOperation::Get, typeArgs,
                                         {base, indexValue}, emitter, context);
      }
      if (container == StandardContainer::Set) {
        return emitStandardContainerCall(container, ContainerOperation::Contains, typeArgs,
                                         {base, indexValue}, emitter, context);
      }

      const Value contains = emitStandardContainerCall(
          container, ContainerOperation::Contains, typeArgs, {base, indexValue}, emitter, context);
      const uint32_t labelId = emitter.freshLabelId();
      const std::string present = "dictionary.index.present" + std::to_string(labelId);
      const std::string missing = "dictionary.index.missing" + std::to_string(labelId);
      const std::string ready = "dictionary.index.ready" + std::to_string(labelId);
      emitter.emitCondBranch(contains.text, present, missing);

      emitter.emitLabel(present);
      emitter.emitBranch(ready);

      emitter.emitLabel(missing);
      const Value defaultValue = module().emitDefaultValue(typeArgs[1], emitter, context);
      (void)emitStandardContainerCall(container, ContainerOperation::Insert, typeArgs,
                                      {base, indexValue, defaultValue}, emitter, context);
      emitter.emitBranch(ready);

      emitter.emitLabel(ready);
      return emitStandardContainerCall(container, ContainerOperation::Get, typeArgs,
                                       {base, indexValue}, emitter, context);
    }

    if (base.type.kind() == TypeKind::Array) {
      const Type elementType = base.type.elementType();
      const std::string pointer =
          memory_.emitArrayElementPointer(base, indexValue, elementType, emitter, context);
      const std::string result = memory_.emitBufferLoad(elementType, pointer, emitter);
      Value loaded{result, elementType, false};
      if (ownership_.typeNeedsDrop(elementType, context) &&
          (ownership == LLVMGenerator::OwnershipMode::Own || base.owned)) {
        loaded = ownership_.emitCloneValue(loaded, emitter, context);
      }
      ownership_.emitReleaseIfOwned(base, emitter, context);
      return loaded;
    }

    const std::string length = emitter.freshTemp();
    emitter.line(length + " = call i64 @strlen(ptr " + base.text + ")");
    memory_.emitBoundsCheck(length, indexValue, emitter, context, "string index out of bounds\n");

    const std::string pointer = emitter.freshTemp();
    emitter.line(pointer + " = getelementptr inbounds i8, ptr " + base.text + ", i32 " +
                 indexValue.text);
    const std::string byte = emitter.freshTemp();
    emitter.line(byte + " = load i8, ptr " + pointer);
    const std::string result = emitter.freshTemp();
    emitter.line(result + " = zext i8 " + byte + " to i32");
    ownership_.emitReleaseIfOwned(base, emitter, context);
    return Value{result, Type::i32()};
  }

  Value ExpressionEmitter::emitCheckedF64ToIntegerCast(const Value& source,
                                                       const Type& targetType,
                                                       IREmitter& emitter,
                                                       FunctionCodegenContext& context) const {
    const IntegerTypeInfo& integer = *integerTypeInfo(targetType);
    // The input must truncate into the target's range, so it must lie strictly between one
    // below the minimum and one above the maximum. A double holds both bounds exactly.
    const uint32_t valueBits = integer.isSigned ? integer.bitWidth - 1 : integer.bitWidth;
    const double maximumInput = std::ldexp(1.0, static_cast<int>(valueBits));
    const double minimumInput = integer.isSigned ? -maximumInput - 1.0 : -1.0;

    const std::string aboveMinimum = emitter.freshTemp();
    emitter.line(aboveMinimum + " = fcmp ogt double " + source.text + ", " +
                 formatLLVMFloatLiteral(minimumInput));
    const std::string belowMaximum = emitter.freshTemp();
    emitter.line(belowMaximum + " = fcmp olt double " + source.text + ", " +
                 formatLLVMFloatLiteral(maximumInput));
    const std::string inRange = emitter.freshTemp();
    emitter.line(inRange + " = and i1 " + aboveMinimum + ", " + belowMaximum);
    memory_.emitTrapUnless(inRange, "cast", emitter, context,
                           "invalid f64 to " + targetType.name() + " cast\n");

    const std::string result = emitter.freshTemp();
    emitter.line(result + " = " + (integer.isSigned ? "fptosi" : "fptoui") + " double " +
                 source.text + " to " + LLVMType(targetType));
    return Value{result, targetType};
  }

  Value ExpressionEmitter::emitCheckedIntegerCast(const Value& source, const Type& targetType,
                                                  IREmitter& emitter,
                                                  FunctionCodegenContext& context) const {
    const IntegerTypeInfo& from = *integerTypeInfo(source.type);
    const IntegerTypeInfo& to = *integerTypeInfo(targetType);
    const std::string fromType = LLVMType(source.type);

    // The value fits when it is within the target's minimum and maximum, compared in the source
    // type. Each bound is checked only when the source can go past it.
    std::string inRange;
    const auto requireInRange = [&](const std::string& check) {
      if (inRange.empty()) {
        inRange = check;
        return;
      }
      const std::string both = emitter.freshTemp();
      emitter.line(both + " = and i1 " + inRange + ", " + check);
      inRange = both;
    };
    if (from.isSigned && (!to.isSigned || to.bitWidth < from.bitWidth)) {
      const std::string minimum =
          to.isSigned ? "-" + std::to_string(integerMaxValue(to) + 1) : "0";
      const std::string aboveMinimum = emitter.freshTemp();
      emitter.line(aboveMinimum + " = icmp sge " + fromType + " " + source.text + ", " + minimum);
      requireInRange(aboveMinimum);
    }
    if (integerMaxValue(from) > integerMaxValue(to)) {
      const std::string belowMaximum = emitter.freshTemp();
      emitter.line(belowMaximum + " = icmp " + (from.isSigned ? "sle " : "ule ") + fromType + " " +
                   source.text + ", " + std::to_string(integerMaxValue(to)));
      requireInRange(belowMaximum);
    }
    if (!inRange.empty()) {
      memory_.emitTrapUnless(inRange, "cast", emitter, context,
                             "invalid " + source.type.name() + " to " + targetType.name() +
                                 " cast\n");
    }

    if (to.bitWidth == from.bitWidth) {
      return Value{source.text, targetType};
    }
    const std::string result = emitter.freshTemp();
    const std::string conversion =
        to.bitWidth < from.bitWidth ? "trunc" : (from.isSigned ? "sext" : "zext");
    emitter.line(result + " = " + conversion + " " + fromType + " " + source.text + " to " +
                 LLVMType(targetType));
    return Value{result, targetType};
  }

  Value ExpressionEmitter::generateCastExpression(const ast::CastExpression& cast,
                                                  IREmitter& emitter,
                                                  FunctionCodegenContext& context) const {
    const Value source = generateRvalue(*cast.expression, emitter, context, castOperandHint(cast));
    const Type targetType = cast.targetType;

    if (source.type == targetType)
      return source;

    const IntegerTypeInfo* sourceInteger = integerTypeInfo(source.type);
    const IntegerTypeInfo* targetInteger = integerTypeInfo(targetType);

    if (sourceInteger != nullptr && targetInteger != nullptr) {
      return emitCheckedIntegerCast(source, targetType, emitter, context);
    }

    if (sourceInteger != nullptr && targetType == Type::f64()) {
      const std::string result = emitter.freshTemp();
      emitter.line(result + " = " + (sourceInteger->isSigned ? "sitofp " : "uitofp ") +
                   LLVMType(source.type) + " " + source.text + " to double");
      return Value{result, Type::f64()};
    }

    if (source.type == Type::f64() && targetInteger != nullptr) {
      return emitCheckedF64ToIntegerCast(source, targetType, emitter, context);
    }

    if (source.type == Type::boolean() && targetInteger != nullptr) {
      const std::string result = emitter.freshTemp();
      emitter.line(result + " = zext i1 " + source.text + " to " + LLVMType(targetType));
      return Value{result, targetType};
    }

    if (sourceInteger != nullptr && targetType == Type::boolean()) {
      const std::string result = emitter.freshTemp();
      emitter.line(result + " = icmp ne " + LLVMType(source.type) + " " + source.text + ", 0");
      return Value{result, Type::boolean()};
    }

    throw CompileError("codegen: unsupported cast");
  }

  std::string ExpressionEmitter::generateCondition(const ast::Expression& expression,
                                                   IREmitter& emitter,
                                                   FunctionCodegenContext& context) const {
    const Value value = generateRvalue(expression, emitter, context);
    if (value.type != Type::boolean())
      throw CompileError("codegen: condition must be bool");
    return value.text;
  }

  Value ExpressionEmitter::generateRvalue(const ast::Expression& expression, IREmitter& emitter,
                                          FunctionCodegenContext& context,
                                          std::optional<Type> expectedType,
                                          LLVMGenerator::OwnershipMode ownership) const {
    ExpressionVisitor visitor(*this, emitter, context, std::move(expectedType), ownership);
    expression.accept(visitor);
    return visitor.result();
  }

} // namespace noria::codegen_detail
