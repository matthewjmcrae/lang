#include "CodegenInternal.hpp"

#include "noria/Diagnostic.hpp"

#include "CodegenSupport.hpp"

#include <stdint.h>
#include <string>

namespace noria::codegen_detail {

  Value ExpressionEmitter::generateStringConcatExpression(const Value& left, const Value& right,
                                                          IREmitter& emitter,
                                                          FunctionCodegenContext& context) const {
    const std::string leftLength = emitter.freshTemp();
    emitter.line(leftLength + " = call i64 @strlen(ptr " + left.text + ")");
    const std::string rightLength = emitter.freshTemp();
    emitter.line(rightLength + " = call i64 @strlen(ptr " + right.text + ")");
    const std::string sumLength = emitter.freshTemp();
    emitter.line(sumLength + " = add i64 " + leftLength + ", " + rightLength);
    const std::string payloadSize = emitter.freshTemp();
    emitter.line(payloadSize + " = add i64 " + sumLength + ", 1");
    const std::string size = emitter.freshTemp();
    emitter.line(size + " = add i64 " + payloadSize + ", 4");
    const std::string allocation = memory_.emitCheckedMalloc(size, emitter, context);
    emitter.line("store i32 1, ptr " + allocation);
    const std::string buffer = emitter.freshTemp();
    emitter.line(buffer + " = getelementptr i8, ptr " + allocation + ", i64 4");
    emitter.line("call ptr @strcpy(ptr " + buffer + ", ptr " + left.text + ")");
    emitter.line("call ptr @strcat(ptr " + buffer + ", ptr " + right.text + ")");
    ownership_.emitReleaseIfOwned(left, emitter, context);
    ownership_.emitReleaseIfOwned(right, emitter, context);
    return Value{buffer, Type::str(), true};
  }

  Value ExpressionEmitter::generateCollectionAddExpression(const Value& left, const Value& right,
                                                           IREmitter& emitter,
                                                           FunctionCodegenContext& context) const {
    if (left.type.kind() == TypeKind::Array && right.type.kind() == TypeKind::Array) {
      return generateArrayAddExpression(left, right, emitter, context);
    }
    if (left.type.kind() == TypeKind::Struct && right.type.kind() == TypeKind::Struct) {
      return generateSequenceAddExpression(left, right, emitter, context);
    }
    throw CompileError("codegen: internal error: invalid collection addition operands");
  }

  Value ExpressionEmitter::generateArrayAddExpression(const Value& left, const Value& right,
                                                      IREmitter& emitter,
                                                      FunctionCodegenContext& context) const {
    if (left.type != right.type) {
      throw CompileError("codegen: internal error: invalid array addition operands");
    }

    const Type elementType = left.type.elementType();
    const std::string leftLength = emitter.freshTemp();
    emitter.line(leftLength + " = load i64, ptr " + left.text);
    const std::string rightLength = emitter.freshTemp();
    emitter.line(rightLength + " = load i64, ptr " + right.text);
    const std::string sameLength = emitter.freshTemp();
    emitter.line(sameLength + " = icmp eq i64 " + leftLength + ", " + rightLength);
    memory_.emitTrapUnless(sameLength, "array.add.length", emitter, context,
                           "noria: runtime error: array addition requires equal lengths\n");

    const std::string payloadBytes = emitter.freshTemp();
    emitter.line(payloadBytes + " = mul i64 " + leftLength + ", " +
                 std::to_string(elementSizeInBytes(elementType)));
    const std::string totalBytes = emitter.freshTemp();
    emitter.line(totalBytes + " = add i64 " + payloadBytes + ", 8");
    const std::string result = memory_.emitCheckedMalloc(totalBytes, emitter, context);
    emitter.line("store i64 " + leftLength + ", ptr " + result);

    const std::string leftElements = emitter.freshTemp();
    emitter.line(leftElements + " = getelementptr inbounds i8, ptr " + left.text + ", i64 8");
    const std::string rightElements = emitter.freshTemp();
    emitter.line(rightElements + " = getelementptr inbounds i8, ptr " + right.text + ", i64 8");
    const std::string resultElements = emitter.freshTemp();
    emitter.line(resultElements + " = getelementptr inbounds i8, ptr " + result + ", i64 8");

    const uint32_t labelId = emitter.freshLabelId();
    const std::string indexSlot = emitter.freshTemp();
    emitter.line(indexSlot + " = alloca i64");
    emitter.line("store i64 0, ptr " + indexSlot);
    const std::string conditionLabel = "array.add.cond" + std::to_string(labelId);
    const std::string bodyLabel = "array.add.body" + std::to_string(labelId);
    const std::string endLabel = "array.add.end" + std::to_string(labelId);
    emitter.emitBranch(conditionLabel);
    emitter.emitLabel(conditionLabel);
    const std::string index64 = emitter.freshTemp();
    emitter.line(index64 + " = load i64, ptr " + indexSlot);
    const std::string inRange = emitter.freshTemp();
    emitter.line(inRange + " = icmp ult i64 " + index64 + ", " + leftLength);
    emitter.emitCondBranch(inRange, bodyLabel, endLabel);

    emitter.emitLabel(bodyLabel);
    const std::string index = emitter.freshTemp();
    emitter.line(index + " = trunc i64 " + index64 + " to i32");
    const Value indexValue{index, Type::i32()};
    const std::string leftPointer = memory_.emitRawBufferElementPointer(
        Value{leftElements, Type::rawPtr()}, indexValue, elementType, emitter);
    const std::string rightPointer = memory_.emitRawBufferElementPointer(
        Value{rightElements, Type::rawPtr()}, indexValue, elementType, emitter);
    const Value leftElement{memory_.emitBufferLoad(elementType, leftPointer, emitter), elementType};
    const Value rightElement{memory_.emitBufferLoad(elementType, rightPointer, emitter),
                             elementType};
    const Value sum = generateElementAddExpression(leftElement, rightElement, emitter, context);
    const std::string resultPointer = memory_.emitRawBufferElementPointer(
        Value{resultElements, Type::rawPtr()}, indexValue, elementType, emitter);
    memory_.emitBufferStore(elementType, sum.text, resultPointer, emitter);
    const std::string nextIndex = emitter.freshTemp();
    emitter.line(nextIndex + " = add i64 " + index64 + ", 1");
    emitter.line("store i64 " + nextIndex + ", ptr " + indexSlot);
    emitter.emitBranch(conditionLabel);
    emitter.emitLabel(endLabel);
    ownership_.emitReleaseIfOwned(left, emitter, context);
    ownership_.emitReleaseIfOwned(right, emitter, context);
    return Value{result, left.type, true};
  }

  Value ExpressionEmitter::generateSequenceAddExpression(const Value& left, const Value& right,
                                                         IREmitter& emitter,
                                                         FunctionCodegenContext& context) const {
    const auto specialization =
        context.module.structSpecializationTypeArgs.find(left.type.structName());
    if (left.type != right.type ||
        specialization == context.module.structSpecializationTypeArgs.end() ||
        specialization->second.size() != 2 ||
        specialization->second[1].kind() != TypeKind::ImplTag) {
      throw CompileError("codegen: internal error: invalid sequence addition operands");
    }

    const Type elementType = specialization->second[0];
    const ImplementationTag tag = specialization->second[1].implementationTagValue();
    if (tag != ImplementationTag::Arr && tag != ImplementationTag::List) {
      throw CompileError("codegen: internal error: unsupported sequence implementation");
    }

    const std::string leftHandle = emitter.freshTemp();
    emitter.line(leftHandle + " = extractvalue " + LLVMType(left.type) + " " + left.text + ", 0");
    const std::string rightHandle = emitter.freshTemp();
    emitter.line(rightHandle + " = extractvalue " + LLVMType(right.type) + " " + right.text +
                 ", 0");

    const std::string leftLengthPointer = emitter.freshTemp();
    const std::string rightLengthPointer = emitter.freshTemp();
    const uint32_t lengthOffset = tag == ImplementationTag::Arr ? 0 : 16;
    emitter.line(leftLengthPointer + " = getelementptr i8, ptr " + leftHandle + ", i32 " +
                 std::to_string(lengthOffset));
    emitter.line(rightLengthPointer + " = getelementptr i8, ptr " + rightHandle + ", i32 " +
                 std::to_string(lengthOffset));
    const std::string leftLength = emitter.freshTemp();
    emitter.line(leftLength + " = load i32, ptr " + leftLengthPointer);
    const std::string rightLength = emitter.freshTemp();
    emitter.line(rightLength + " = load i32, ptr " + rightLengthPointer);
    const std::string sameLength = emitter.freshTemp();
    emitter.line(sameLength + " = icmp eq i32 " + leftLength + ", " + rightLength);
    memory_.emitTrapUnless(sameLength, "sequence.add.length", emitter, context,
                           "noria: runtime error: sequence addition requires equal lengths\n");

    const uint32_t labelId = emitter.freshLabelId();
    const std::string indexSlot = emitter.freshTemp();
    emitter.line(indexSlot + " = alloca i32");
    emitter.line("store i32 0, ptr " + indexSlot);
    const std::string conditionLabel = "sequence.add.cond" + std::to_string(labelId);
    const std::string bodyLabel = "sequence.add.body" + std::to_string(labelId);
    const std::string endLabel = "sequence.add.end" + std::to_string(labelId);

    std::string resultHandle;
    std::string leftData;
    std::string rightData;
    std::string leftNodeSlot;
    std::string rightNodeSlot;
    if (tag == ImplementationTag::Arr) {
      resultHandle = memory_.emitCheckedMalloc("16", emitter, context);
      const std::string needsMinimumCapacity = emitter.freshTemp();
      emitter.line(needsMinimumCapacity + " = icmp slt i32 " + leftLength + ", 4");
      const std::string capacity = emitter.freshTemp();
      emitter.line(capacity + " = select i1 " + needsMinimumCapacity + ", i32 4, i32 " +
                   leftLength);
      const std::string dataBytes = emitter.freshTemp();
      emitter.line(dataBytes + " = mul i32 " + capacity + ", " +
                   std::to_string(elementSizeInBytes(elementType)));
      const std::string dataBytes64 = emitter.freshTemp();
      emitter.line(dataBytes64 + " = sext i32 " + dataBytes + " to i64");
      const std::string resultData = memory_.emitCheckedMalloc(dataBytes64, emitter, context);
      emitter.line("store i32 " + leftLength + ", ptr " + resultHandle);
      const std::string resultCapacityPointer = emitter.freshTemp();
      emitter.line(resultCapacityPointer + " = getelementptr i8, ptr " + resultHandle + ", i32 4");
      emitter.line("store i32 " + capacity + ", ptr " + resultCapacityPointer);
      const std::string resultDataPointer = emitter.freshTemp();
      emitter.line(resultDataPointer + " = getelementptr i8, ptr " + resultHandle + ", i32 8");
      emitter.line("store ptr " + resultData + ", ptr " + resultDataPointer);

      const std::string leftDataPointer = emitter.freshTemp();
      emitter.line(leftDataPointer + " = getelementptr i8, ptr " + leftHandle + ", i32 8");
      leftData = emitter.freshTemp();
      emitter.line(leftData + " = load ptr, ptr " + leftDataPointer);
      const std::string rightDataPointer = emitter.freshTemp();
      emitter.line(rightDataPointer + " = getelementptr i8, ptr " + rightHandle + ", i32 8");
      rightData = emitter.freshTemp();
      emitter.line(rightData + " = load ptr, ptr " + rightDataPointer);
      emitter.emitBranch(conditionLabel);

      emitter.emitLabel(conditionLabel);
      const std::string index = emitter.freshTemp();
      emitter.line(index + " = load i32, ptr " + indexSlot);
      const std::string inRange = emitter.freshTemp();
      emitter.line(inRange + " = icmp slt i32 " + index + ", " + leftLength);
      emitter.emitCondBranch(inRange, bodyLabel, endLabel);
      emitter.emitLabel(bodyLabel);
      const Value indexValue{index, Type::i32()};
      const std::string leftPointer = memory_.emitRawBufferElementPointer(
          Value{leftData, Type::rawPtr()}, indexValue, elementType, emitter);
      const std::string rightPointer = memory_.emitRawBufferElementPointer(
          Value{rightData, Type::rawPtr()}, indexValue, elementType, emitter);
      const Value leftElement{memory_.emitBufferLoad(elementType, leftPointer, emitter),
                              elementType};
      const Value rightElement{memory_.emitBufferLoad(elementType, rightPointer, emitter),
                               elementType};
      const Value sum = generateElementAddExpression(leftElement, rightElement, emitter, context);
      const std::string resultPointer = memory_.emitRawBufferElementPointer(
          Value{resultData, Type::rawPtr()}, indexValue, elementType, emitter);
      memory_.emitBufferStore(elementType, sum.text, resultPointer, emitter);
      const std::string nextIndex = emitter.freshTemp();
      emitter.line(nextIndex + " = add i32 " + index + ", 1");
      emitter.line("store i32 " + nextIndex + ", ptr " + indexSlot);
      emitter.emitBranch(conditionLabel);
      emitter.emitLabel(endLabel);
    } else {
      resultHandle = memory_.emitCheckedMalloc("20", emitter, context);
      emitter.line("store ptr " + resultHandle + ", ptr " + resultHandle);
      const std::string resultNextPointer = emitter.freshTemp();
      emitter.line(resultNextPointer + " = getelementptr i8, ptr " + resultHandle + ", i32 8");
      emitter.line("store ptr " + resultHandle + ", ptr " + resultNextPointer);
      const std::string resultLengthPointer = emitter.freshTemp();
      emitter.line(resultLengthPointer + " = getelementptr i8, ptr " + resultHandle + ", i32 16");
      emitter.line("store i32 0, ptr " + resultLengthPointer);

      const std::string leftFirstPointer = emitter.freshTemp();
      emitter.line(leftFirstPointer + " = getelementptr i8, ptr " + leftHandle + ", i32 8");
      const std::string leftFirst = emitter.freshTemp();
      emitter.line(leftFirst + " = load ptr, ptr " + leftFirstPointer);
      const std::string rightFirstPointer = emitter.freshTemp();
      emitter.line(rightFirstPointer + " = getelementptr i8, ptr " + rightHandle + ", i32 8");
      const std::string rightFirst = emitter.freshTemp();
      emitter.line(rightFirst + " = load ptr, ptr " + rightFirstPointer);
      leftNodeSlot = emitter.freshTemp();
      rightNodeSlot = emitter.freshTemp();
      emitter.line(leftNodeSlot + " = alloca ptr");
      emitter.line(rightNodeSlot + " = alloca ptr");
      emitter.line("store ptr " + leftFirst + ", ptr " + leftNodeSlot);
      emitter.line("store ptr " + rightFirst + ", ptr " + rightNodeSlot);
      emitter.emitBranch(conditionLabel);

      emitter.emitLabel(conditionLabel);
      const std::string index = emitter.freshTemp();
      emitter.line(index + " = load i32, ptr " + indexSlot);
      const std::string inRange = emitter.freshTemp();
      emitter.line(inRange + " = icmp slt i32 " + index + ", " + leftLength);
      emitter.emitCondBranch(inRange, bodyLabel, endLabel);
      emitter.emitLabel(bodyLabel);
      const std::string leftNode = emitter.freshTemp();
      emitter.line(leftNode + " = load ptr, ptr " + leftNodeSlot);
      const std::string rightNode = emitter.freshTemp();
      emitter.line(rightNode + " = load ptr, ptr " + rightNodeSlot);
      const Value valueIndex{std::to_string(16 / elementSizeInBytes(elementType)), Type::i32()};
      const std::string leftPointer = memory_.emitRawBufferElementPointer(
          Value{leftNode, Type::rawPtr()}, valueIndex, elementType, emitter);
      const std::string rightPointer = memory_.emitRawBufferElementPointer(
          Value{rightNode, Type::rawPtr()}, valueIndex, elementType, emitter);
      const Value leftElement{memory_.emitBufferLoad(elementType, leftPointer, emitter),
                              elementType};
      const Value rightElement{memory_.emitBufferLoad(elementType, rightPointer, emitter),
                               elementType};
      const Value sum = generateElementAddExpression(leftElement, rightElement, emitter, context);

      const std::string newNode = memory_.emitCheckedMalloc(
          std::to_string(16 + elementSizeInBytes(elementType)), emitter, context);
      const std::string newValuePointer = memory_.emitRawBufferElementPointer(
          Value{newNode, Type::rawPtr()}, valueIndex, elementType, emitter);
      memory_.emitBufferStore(elementType, sum.text, newValuePointer, emitter);
      const std::string resultLast = emitter.freshTemp();
      emitter.line(resultLast + " = load ptr, ptr " + resultHandle);
      emitter.line("store ptr " + resultLast + ", ptr " + newNode);
      const std::string newNextPointer = emitter.freshTemp();
      emitter.line(newNextPointer + " = getelementptr i8, ptr " + newNode + ", i32 8");
      emitter.line("store ptr " + resultHandle + ", ptr " + newNextPointer);
      const std::string resultLastNextPointer = emitter.freshTemp();
      emitter.line(resultLastNextPointer + " = getelementptr i8, ptr " + resultLast + ", i32 8");
      emitter.line("store ptr " + newNode + ", ptr " + resultLastNextPointer);
      emitter.line("store ptr " + newNode + ", ptr " + resultHandle);

      const std::string leftNextPointer = emitter.freshTemp();
      emitter.line(leftNextPointer + " = getelementptr i8, ptr " + leftNode + ", i32 8");
      const std::string leftNext = emitter.freshTemp();
      emitter.line(leftNext + " = load ptr, ptr " + leftNextPointer);
      emitter.line("store ptr " + leftNext + ", ptr " + leftNodeSlot);
      const std::string rightNextPointer = emitter.freshTemp();
      emitter.line(rightNextPointer + " = getelementptr i8, ptr " + rightNode + ", i32 8");
      const std::string rightNext = emitter.freshTemp();
      emitter.line(rightNext + " = load ptr, ptr " + rightNextPointer);
      emitter.line("store ptr " + rightNext + ", ptr " + rightNodeSlot);
      const std::string nextIndex = emitter.freshTemp();
      emitter.line(nextIndex + " = add i32 " + index + ", 1");
      emitter.line("store i32 " + nextIndex + ", ptr " + indexSlot);
      emitter.emitBranch(conditionLabel);
      emitter.emitLabel(endLabel);
      emitter.line("store i32 " + leftLength + ", ptr " + resultLengthPointer);
    }

    const std::string result = emitter.freshTemp();
    emitter.line(result + " = insertvalue " + LLVMType(left.type) + " undef, ptr " + resultHandle +
                 ", 0");
    ownership_.emitReleaseIfOwned(left, emitter, context);
    ownership_.emitReleaseIfOwned(right, emitter, context);
    return Value{result, left.type, true};
  }

  Value ExpressionEmitter::generateElementAddExpression(const Value& left, const Value& right,
                                                        IREmitter& emitter,
                                                        FunctionCodegenContext& context) const {
    if (left.type != right.type) {
      throw CompileError("codegen: internal error: mismatched collection element types");
    }
    if (left.type.kind() == TypeKind::Array) {
      return generateArrayAddExpression(left, right, emitter, context);
    }
    if (left.type == Type::str()) {
      return generateStringConcatExpression(left, right, emitter, context);
    }
    const std::string result = emitter.freshTemp();
    if (left.type == Type::f64()) {
      emitter.line(result + " = fadd double " + left.text + ", " + right.text);
      return Value{result, Type::f64()};
    }
    if (left.type == Type::i32()) {
      emitter.line(result + " = add i32 " + left.text + ", " + right.text);
      return Value{result, Type::i32()};
    }
    throw CompileError("codegen: internal error: unsupported collection element addition");
  }

} // namespace noria::codegen_detail
