#pragma once

#include "noria/Ast.hpp"
#include "noria/Types.hpp"

#include <filesystem>
#include <memory>
#include <optional>
#include <string>
#include <unordered_map>
#include <vector>

namespace noria {

  // Where the sources are, for line-number debug info (`noria -g`).
  struct DebugInfoOptions {
    // The name the root module's locations carry in SourceLocation::file.
    std::string rootFileName;
    // Where standard library modules were loaded from. It turns a module name such as
    // `std::heap`, which is what their locations carry, into a file path.
    std::optional<std::filesystem::path> stdlibRoot;
  };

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
    // Makes generate() write line-number debug info. Without this call the IR has none.
    void setDebugInfo(DebugInfoOptions options);
    std::string generate(const ast::Module& module) const;

    enum class OwnershipMode {
      Borrow,
      Own,
    };

  private:
    class Impl;
    std::unique_ptr<Impl> impl_;
  };

} // namespace noria
