#include "CodegenInternal.hpp"

#include "CodegenSupport.hpp"
#include "noria/ModuleResolver.hpp"

#include <filesystem>
#include <optional>
#include <stddef.h>
#include <stdint.h>
#include <string>
#include <string_view>
#include <system_error>
#include <utility>

namespace noria::codegen_detail {

  namespace {

    // DWARF 4 is read by LLVM's and Apple's debuggers and symbolizers alike.
    constexpr uint32_t dwarfVersion = 4;
    // The version of LLVM's debug metadata format. LLVM drops all debug info when the module
    // does not state it.
    constexpr uint32_t debugInfoVersion = 3;

    // Stands in for the name of a source that has none, such as one compiled from memory.
    constexpr std::string_view unnamedSource = "<source>";

    std::string metadataString(std::string_view text) {
      return "\"" + escapeForLLVMString(text) + "\"";
    }

    std::string nodeReference(uint32_t id) {
      return "!" + std::to_string(id);
    }

  } // namespace

  DebugInfoBuilder::DebugInfoBuilder(const DebugInfoOptions& options) : options_(options) {
    // The compile unit names the root file, which is numbered after it, so its text comes last.
    compileUnitId_ = addNode({});
    const uint32_t dwarfVersionFlag =
        addNode("!{i32 7, !\"Dwarf Version\", i32 " + std::to_string(dwarfVersion) + "}");
    const uint32_t debugInfoVersionFlag =
        addNode("!{i32 2, !\"Debug Info Version\", i32 " + std::to_string(debugInfoVersion) + "}");
    namedNodes_ = "!llvm.dbg.cu = !{" + nodeReference(compileUnitId_) + "}\n" +
                  "!llvm.module.flags = !{" + nodeReference(dwarfVersionFlag) + ", " +
                  nodeReference(debugInfoVersionFlag) + "}\n";

    // DWARF has no language code for Noria, so the unit says C. LineTablesOnly asks LLVM for
    // function names and line tables, and no variables or types.
    nodes_[compileUnitId_] = "distinct !DICompileUnit(language: DW_LANG_C, file: " +
                             nodeReference(fileId(options_.rootFileName)) +
                             ", producer: \"noria\", isOptimized: false, runtimeVersion: 0, "
                             "emissionKind: LineTablesOnly)";

    const uint32_t noTypes = addNode("!{}");
    subroutineTypeId_ = addNode("!DISubroutineType(types: " + nodeReference(noTypes) + ")");
  }

  uint32_t DebugInfoBuilder::beginFunction(const ast::Function& function) {
    const std::string file = nodeReference(fileId(function.location.file));
    const std::string line = std::to_string(function.location.line);
    currentSubprogramId_ =
        addNode("distinct !DISubprogram(name: " + metadataString(function.name) +
                ", scope: " + file + ", file: " + file + ", line: " + line +
                ", type: " + nodeReference(subroutineTypeId_) + ", scopeLine: " + line +
                ", spFlags: DISPFlagDefinition, unit: " + nodeReference(compileUnitId_) + ")");
    locations_.clear();
    return currentSubprogramId_;
  }

  uint32_t DebugInfoBuilder::locationId(uint32_t line, uint32_t column) {
    // LLVM stores a column in 16 bits and rejects a larger one. Zero means the column is unknown.
    if (column > UINT16_MAX) {
      column = 0;
    }

    const uint64_t key = (static_cast<uint64_t>(line) << 32) | column;
    if (const auto known = locations_.find(key); known != locations_.end()) {
      return known->second;
    }

    std::string text = "!DILocation(line: " + std::to_string(line);
    if (column != 0) {
      text += ", column: " + std::to_string(column);
    }
    text += ", scope: " + nodeReference(currentSubprogramId_) + ")";
    const uint32_t id = addNode(std::move(text));
    locations_.emplace(key, id);
    return id;
  }

  std::string DebugInfoBuilder::moduleMetadata() const {
    std::string metadata = namedNodes_;
    for (size_t id{}; id < nodes_.size(); ++id) {
      metadata += "!" + std::to_string(id) + " = " + nodes_[id] + "\n";
    }
    return metadata;
  }

  uint32_t DebugInfoBuilder::addNode(std::string text) {
    nodes_.push_back(std::move(text));
    return static_cast<uint32_t>(nodes_.size() - 1);
  }

  uint32_t DebugInfoBuilder::fileId(const std::string& file) {
    for (const FileNode& known : files_) {
      if (known.name == file) {
        return known.id;
      }
    }

    // A standard library location carries the module's name, not its file.
    std::filesystem::path path = file;
    if (file != options_.rootFileName && options_.stdlibRoot) {
      if (std::optional<std::filesystem::path> stdlibFile =
              stdlibModuleFile(*options_.stdlibRoot, file)) {
        path = std::move(*stdlibFile);
      }
    }

    // Debuggers find a source by its absolute path. If the working directory cannot be read, the
    // path stays as given.
    std::error_code error;
    if (const std::filesystem::path absolute = std::filesystem::absolute(path, error); !error) {
      path = absolute.lexically_normal();
    }

    std::string name = path.filename().string();
    std::string directory = path.parent_path().string();
    if (name.empty()) {
      name = unnamedSource;
      directory.clear();
    }

    const uint32_t id = addNode("!DIFile(filename: " + metadataString(name) +
                                ", directory: " + metadataString(directory) + ")");
    files_.push_back({file, id});
    return id;
  }

} // namespace noria::codegen_detail
