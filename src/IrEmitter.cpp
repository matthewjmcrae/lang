#include "noria/IrEmitter.hpp"

#include <stdint.h>
#include <string>
#include <utility>

namespace noria {

  IREmitter::IREmitter(std::ostringstream& out, uint32_t nextTemporary, uint32_t nextLabel)
      : out_(out), nextTemporary_(nextTemporary), nextLabel_(nextLabel) {}

  std::string IREmitter::freshTemp() {
    return "%t" + std::to_string(nextTemporary_++);
  }

  uint32_t IREmitter::freshTempCounter() {
    return nextTemporary_++;
  }

  uint32_t IREmitter::freshLabelId() {
    return nextLabel_++;
  }

  void IREmitter::emitLoad(const Type& type, const std::string& slot, const std::string& result) {
    out_ << "  " << result << " = load " << LLVMType(type) << ", ptr " << slot << debugAttachment_
         << "\n";
  }

  void IREmitter::emitStore(const Type& type, const std::string& value, const std::string& slot) {
    out_ << "  store " << LLVMType(type) << " " << value << ", ptr " << slot << debugAttachment_
         << "\n";
  }

  void IREmitter::emitAlloca(const Type& type, const std::string& slot) {
    out_ << "  " << slot << " = alloca " << LLVMType(type) << debugAttachment_ << "\n";
  }

  void IREmitter::emitBranch(const std::string& label) {
    out_ << "  br label %" << label << debugAttachment_ << "\n";
  }

  void IREmitter::emitCondBranch(const std::string& condition, const std::string& thenLabel,
                                 const std::string& elseLabel) {
    out_ << "  br i1 " << condition << ", label %" << thenLabel << ", label %" << elseLabel
         << debugAttachment_ << "\n";
  }

  void IREmitter::emitLabel(const std::string& name) {
    out_ << name << ":\n";
  }

  void IREmitter::line(const std::string& text) {
    out_ << "  " << text << debugAttachment_ << "\n";
  }

  std::string IREmitter::exchangeDebugAttachment(std::string attachment) {
    return std::exchange(debugAttachment_, std::move(attachment));
  }

} // namespace noria
