#pragma once

#include "noria/Ast.hpp"
#include "noria/TestMode.hpp"
#include "noria/Types.hpp"

#include <memory>
#include <string>
#include <unordered_map>
#include <vector>

namespace noria {

  class LLVMGenerator {
  public:
    LLVMGenerator();
    ~LLVMGenerator();
    LLVMGenerator(const LLVMGenerator&) = delete;
    LLVMGenerator& operator=(const LLVMGenerator&) = delete;
    LLVMGenerator(LLVMGenerator&&) noexcept;
    LLVMGenerator& operator=(LLVMGenerator&&) noexcept;

    void setFunctionSpecializationTypeArgs(
        std::unordered_map<std::string, std::vector<Type>> typeArgsByFunction);
    void setStructSpecializationTypeArgs(
        std::unordered_map<std::string, std::vector<Type>> typeArgsByStruct);
    // With TestMode::Run, the program's `main` is replaced by a runner that calls every test.
    std::string generate(const ast::Module& module, TestMode testMode = TestMode::Strip) const;

    enum class OwnershipMode {
      Borrow,
      Own,
    };

  private:
    class Impl;
    std::unique_ptr<Impl> impl_;
  };

} // namespace noria
