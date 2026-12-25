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
    void emitBranch(const std::string& label);
    void emitCondBranch(const std::string& condition, const std::string& thenLabel,
                        const std::string& elseLabel);
    void emitLabel(const std::string& name);
    void line(const std::string& text);

  private:
    std::ostringstream& out_;
    uint32_t nextTemporary_;
    uint32_t nextLabel_;
  };

} // namespace noria
