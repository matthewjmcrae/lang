#pragma once

#include "noria/Types.hpp"

#include <sstream>
#include <stdint.h>
#include <string>

namespace noria {

  class IREmitter {
  public:
    IREmitter(std::ostringstream& out, uint32_t nextTemporary = 0, uint32_t nextLabel = 0);

    std::string freshTemp();
    uint32_t freshTempCounter();
    uint32_t freshLabelId();

    void emitLoad(const Type& type, const std::string& slot, const std::string& result);
    void emitStore(const Type& type, const std::string& value, const std::string& slot);
    void emitAlloca(const Type& type, const std::string& slot);
    // Stores `value` in a fresh alloca of `type` and returns the slot, for code that needs the
    // value's address, such as a field pointer into a struct held in a register.
    std::string emitSpill(const Type& type, const std::string& value);
    void emitBranch(const std::string& label);
    void emitCondBranch(const std::string& condition, const std::string& thenLabel,
                        const std::string& elseLabel);
    void emitLabel(const std::string& name);
    void line(const std::string& text);

    // Emits a loop that calls `emitBody(index)` for each i64 `index` from 0 up to, not including,
    // the i64 `length`. The labels are `<labelPrefix>.cond<N>`, `.body<N>` and `.end<N>`. The body
    // must leave the current block open, and the emitter finishes in the end block.
    template <typename EmitBody>
    void emitCountedLoop(const std::string& labelPrefix, const std::string& length,
                         EmitBody&& emitBody) {
      const uint32_t labelId = freshLabelId();
      const std::string indexSlot = freshTemp();
      line(indexSlot + " = alloca i64");
      line("store i64 0, ptr " + indexSlot);
      const std::string conditionLabel = labelPrefix + ".cond" + std::to_string(labelId);
      const std::string bodyLabel = labelPrefix + ".body" + std::to_string(labelId);
      const std::string endLabel = labelPrefix + ".end" + std::to_string(labelId);
      emitBranch(conditionLabel);
      emitLabel(conditionLabel);
      const std::string index = freshTemp();
      line(index + " = load i64, ptr " + indexSlot);
      const std::string inRange = freshTemp();
      line(inRange + " = icmp ult i64 " + index + ", " + length);
      emitCondBranch(inRange, bodyLabel, endLabel);

      emitLabel(bodyLabel);
      emitBody(index);
      const std::string nextIndex = freshTemp();
      line(nextIndex + " = add i64 " + index + ", 1");
      line("store i64 " + nextIndex + ", ptr " + indexSlot);
      emitBranch(conditionLabel);
      emitLabel(endLabel);
    }

  private:
    std::ostringstream& out_;
    uint32_t nextTemporary_;
    uint32_t nextLabel_;
  };

} // namespace noria
