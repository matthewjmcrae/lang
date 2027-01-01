#pragma once

#include "noria/Ast.hpp"
#include "noria/AstVisitor.hpp"
#include "noria/Builtins.hpp"
#include "noria/Codegen.hpp"
#include "noria/Diagnostic.hpp"
#include "noria/HashTable.hpp"
#include "noria/IrEmitter.hpp"
#include "noria/SemanticTables.hpp"

#include "../internal/AstVisitorAdapters.hpp"

#include <optional>
#include <sstream>
#include <stdint.h>
#include <string>
#include <string_view>
#include <unordered_map>
#include <utility>
#include <vector>

namespace noria::codegen_detail {

  struct Value {
    std::string text;
    Type type;
    bool owned = false;
  };

  struct LocalBinding {
    std::string slot;
    Type type;
    bool byteBuffer = false;
    std::string ownedSlot;
  };

  struct Scope {
    std::unordered_map<std::string, LocalBinding> bindings;
    bool containsManaged = false;
  };

  struct FunctionBinding {
    Type returnType;
    std::vector<Type> parameterTypes;
  };

  struct StructLayout {
    std::vector<std::string> fieldNames;
    std::vector<Type> fieldTypes;
    HashTable<std::string, std::size_t> fieldIndex;
  };

  // The line number of an instruction that has no source line of its own, such as the cleanup
  // the compiler adds at the end of a block. Debuggers step over line 0.
  inline constexpr uint32_t noSourceLine = 0;

  // Builds the LLVM debug metadata for `noria -g`: one compile unit, a DIFile per source file, a
  // DISubprogram per emitted function and a DILocation per source position. Nodes are numbered
  // in the order they are first needed, so the output is deterministic.
  class DebugInfoBuilder {
  public:
    explicit DebugInfoBuilder(const DebugInfoOptions& options);

    // Starts the debug scope of `function` and returns the id of its DISubprogram. Locations
    // asked for afterwards belong to this function.
    uint32_t beginFunction(const ast::Function& function);

    // The id of the DILocation for a position in the current function. Pass noSourceLine for an
    // instruction that has no source line.
    uint32_t locationId(uint32_t line, uint32_t column);

    // The module's metadata: the named nodes, then every numbered node.
    std::string moduleMetadata() const;

  private:
    struct FileNode {
      std::string name; // as SourceLocation::file has it
      uint32_t id;
    };

    uint32_t addNode(std::string text);
    uint32_t fileId(const std::string& file);

    DebugInfoOptions options_;
    // The text of node `!N` is nodes_[N].
    std::vector<std::string> nodes_;
    // `!llvm.dbg.cu` and `!llvm.module.flags`, which name the nodes LLVM starts from.
    std::string namedNodes_;
    // A program has few source files, and they are looked up once per function.
    std::vector<FileNode> files_;
    uint32_t compileUnitId_ = 0;
    uint32_t subroutineTypeId_ = 0;
    uint32_t currentSubprogramId_ = 0;
    // The DILocations of the current function, keyed by line and column.
    HashTable<uint64_t, uint32_t> locations_;
  };

  struct ModuleCodegenContext {
    ModuleCodegenContext(const std::unordered_map<std::string, std::vector<Type>>& functionTypeArgs,
                         const std::unordered_map<std::string, std::vector<Type>>& structTypeArgs)
        : functionSpecializationTypeArgs(functionTypeArgs),
          structSpecializationTypeArgs(structTypeArgs) {}

    HashTable<std::string, FunctionBinding> functions;
    HashTable<std::string, StructLayout> structs;
    std::ostringstream globals;
    uint32_t nextStringGlobal = 0;
    // Set only when debug info was asked for.
    std::optional<DebugInfoBuilder> debugInfo;
    const std::unordered_map<std::string, std::vector<Type>>& functionSpecializationTypeArgs;
    const std::unordered_map<std::string, std::vector<Type>>& structSpecializationTypeArgs;
  };

  struct FunctionCodegenContext {
    FunctionCodegenContext(ModuleCodegenContext& moduleContext, std::string functionName)
        : module(moduleContext), currentFunctionName(std::move(functionName)) {}

    ModuleCodegenContext& module;
    std::string currentFunctionName;
    std::vector<Scope> scopes;

    bool declareLocal(const std::string& name, LocalBinding binding, bool managed);
    const LocalBinding& lookupLocal(const std::string& name) const;
  };

  inline bool FunctionCodegenContext::declareLocal(const std::string& name, LocalBinding binding,
                                                   bool managed) {
    if (scopes.empty()) {
      scopes.emplace_back();
    }

    Scope& scope = scopes.back();
    if (scope.bindings.contains(name)) {
      return false;
    }
    if (managed) {
      scope.containsManaged = true;
    }
    scope.bindings.emplace(name, std::move(binding));
    return true;
  }

  inline const LocalBinding& FunctionCodegenContext::lookupLocal(const std::string& name) const {
    for (auto scope = scopes.rbegin(); scope != scopes.rend(); ++scope) {
      const auto local = scope->bindings.find(name);
      if (local != scope->bindings.end()) {
        return local->second;
      }
    }
    throw CompileError("codegen: unknown local variable '" + name + "'");
  }

  // While it is alive, every instruction the emitter writes carries one source position. The
  // previous position comes back when it goes out of scope. Does nothing without debug info.
  class ScopedDebugLocation {
  public:
    ScopedDebugLocation(IREmitter& emitter, FunctionCodegenContext& context, uint32_t line,
                        uint32_t column) {
      if (context.module.debugInfo) {
        emitter_ = &emitter;
        previous_ = emitter.exchangeDebugAttachment(
            ", !dbg !" + std::to_string(context.module.debugInfo->locationId(line, column)));
      }
    }
    ScopedDebugLocation(IREmitter& emitter, FunctionCodegenContext& context,
                        const SourceLocation& location)
        : ScopedDebugLocation(emitter, context, location.line, location.column) {}
    ~ScopedDebugLocation() {
      if (emitter_ != nullptr) {
        emitter_->exchangeDebugAttachment(std::move(previous_));
      }
    }
    ScopedDebugLocation(const ScopedDebugLocation&) = delete;
    ScopedDebugLocation& operator=(const ScopedDebugLocation&) = delete;

  private:
    // Null when debug info is off.
    IREmitter* emitter_ = nullptr;
    std::string previous_;
  };

  // Emits `call @callee(args...)` and returns the result temporary ("" for a void callee).
  std::string emitCall(IREmitter&, const std::string& callee, const Type& returnType,
                       const std::vector<Value>& arguments);
  Value emitStandardContainerCall(StandardContainer, ContainerOperation, const std::vector<Type>&,
                                  const std::vector<Value>&, IREmitter&, FunctionCodegenContext&);
  std::vector<Type> specializedStructTypeArgs(const Type&, const FunctionCodegenContext&);

  class ExpressionEmitter;
  class OwnershipEmitter;
  class ModuleEmitter;
  class StatementEmitter;

  class MemoryEmitter {
  public:
    std::string emitArrayElementPointer(const Value&, const Value&, const Type&, IREmitter&,
                                        FunctionCodegenContext&) const;
    std::string emitRawBufferElementPointer(const Value&, const Value&, const Type&,
                                            IREmitter&) const;
    std::string emitBufferLoad(const Type&, const std::string&, IREmitter&) const;
    void emitBufferStore(const Type&, const std::string&, const std::string&, IREmitter&) const;
    std::string emitCStringPointer(std::string_view, IREmitter&, FunctionCodegenContext&) const;
    void emitRuntimeTrap(IREmitter&, FunctionCodegenContext&, std::string_view) const;
    void emitTrapUnless(const std::string&, std::string_view, IREmitter&, FunctionCodegenContext&,
                        std::string_view) const;
    void emitNullPointerCheck(const std::string&, IREmitter&, FunctionCodegenContext&) const;
    std::string emitCheckedMalloc(const std::string&, IREmitter&, FunctionCodegenContext&) const;
    void emitBoundsCheck(const std::string&, const Value&, IREmitter&, FunctionCodegenContext&,
                         std::string_view) const;
  };

  class StructEmitter {
  public:
    Value generateStructLiteral(const ExpressionEmitter&, const OwnershipEmitter&,
                                const ast::StructLiteral&, IREmitter&,
                                FunctionCodegenContext&) const;
    Value generateFieldAccess(const ExpressionEmitter&, const OwnershipEmitter&,
                              const ast::FieldAccessExpression&, IREmitter&,
                              FunctionCodegenContext&, LLVMGenerator::OwnershipMode) const;
    HashTable<std::string, StructLayout> collectStructLayouts(const ast::Module&) const;
    std::string emitStructTypeDefinitions(const ast::Module&) const;
    const StructLayout& lookupStructLayout(const FunctionCodegenContext&, const Type&) const;
    std::string emitStructFieldPointer(const Type&, const std::string&, std::size_t,
                                       IREmitter&) const;
  };

  class OwnershipEmitter {
  public:
    OwnershipEmitter(const MemoryEmitter& memory, const StructEmitter& structs)
        : memory_(memory), structs_(structs) {}

    bool typeNeedsDrop(const Type&, const FunctionCodegenContext&) const;
    void emitDropValue(const Value&, IREmitter&, FunctionCodegenContext&) const;
    void emitDropLocal(const LocalBinding&, IREmitter&, FunctionCodegenContext&) const;
    void emitDropScope(Scope&, IREmitter&, FunctionCodegenContext&) const;
    void emitDropScopes(std::vector<Scope>&, IREmitter&, FunctionCodegenContext&) const;
    Value emitCloneValue(const Value&, IREmitter&, FunctionCodegenContext&) const;
    void emitStoreManagedLocal(const LocalBinding&, const Value&, IREmitter&) const;
    void emitAssignPlace(const LocalBinding&, Value, IREmitter&, FunctionCodegenContext&) const;
    void emitReleaseIfOwned(const Value&, IREmitter&, FunctionCodegenContext&) const;

  private:
    const MemoryEmitter& memory_;
    const StructEmitter& structs_;
  };

  class BuiltinEmitter {
  public:
    BuiltinEmitter(const MemoryEmitter& memory, const OwnershipEmitter& ownership)
        : memory_(memory), ownership_(ownership) {}

    std::optional<Value> tryGenerateBuiltinCall(const ast::CallExpression&, IREmitter&,
                                                FunctionCodegenContext&,
                                                const ExpressionEmitter&) const;

  private:
    using BuiltinFn = Value (BuiltinEmitter::*)(const ast::CallExpression&, IREmitter&,
                                                FunctionCodegenContext&,
                                                const ExpressionEmitter&) const;

    std::optional<BuiltinFn> builtinEmitterFor(BuiltinId) const;
    Value emitPrintlnBuiltin(const ast::CallExpression&, IREmitter&, FunctionCodegenContext&,
                             const ExpressionEmitter&) const;
    Value emitPrintBuiltin(const ast::CallExpression&, IREmitter&, FunctionCodegenContext&,
                           const ExpressionEmitter&) const;
    Value emitPrintIntBuiltin(const ast::CallExpression&, IREmitter&, FunctionCodegenContext&,
                              const ExpressionEmitter&) const;
    Value emitPrintFloatBuiltin(const ast::CallExpression&, IREmitter&, FunctionCodegenContext&,
                                const ExpressionEmitter&) const;
    Value emitPrintCharBuiltin(const ast::CallExpression&, IREmitter&, FunctionCodegenContext&,
                               const ExpressionEmitter&) const;
    Value emitSqrtBuiltin(const ast::CallExpression&, IREmitter&, FunctionCodegenContext&,
                          const ExpressionEmitter&) const;
    Value emitPowBuiltin(const ast::CallExpression&, IREmitter&, FunctionCodegenContext&,
                         const ExpressionEmitter&) const;
    Value emitLenBuiltin(const ast::CallExpression&, IREmitter&, FunctionCodegenContext&,
                         const ExpressionEmitter&) const;
    Value emitRtAllocBuiltin(const ast::CallExpression&, IREmitter&, FunctionCodegenContext&,
                             const ExpressionEmitter&) const;
    Value emitRtReallocBuiltin(const ast::CallExpression&, IREmitter&, FunctionCodegenContext&,
                               const ExpressionEmitter&) const;
    Value emitRtReleaseBuiltin(const ast::CallExpression&, IREmitter&, FunctionCodegenContext&,
                               const ExpressionEmitter&) const;
    Value emitRtSizeofBuiltin(const ast::CallExpression&, IREmitter&, FunctionCodegenContext&,
                              const ExpressionEmitter&) const;
    Value emitRtLoadBuiltin(const ast::CallExpression&, IREmitter&, FunctionCodegenContext&,
                            const ExpressionEmitter&) const;
    Value emitRtStoreBuiltin(const ast::CallExpression&, IREmitter&, FunctionCodegenContext&,
                             const ExpressionEmitter&) const;
    Value emitRtDropBuiltin(const ast::CallExpression&, IREmitter&, FunctionCodegenContext&,
                            const ExpressionEmitter&) const;
    Value emitRtLoadPtrBuiltin(const ast::CallExpression&, IREmitter&, FunctionCodegenContext&,
                               const ExpressionEmitter&) const;
    Value emitRtStorePtrBuiltin(const ast::CallExpression&, IREmitter&, FunctionCodegenContext&,
                                const ExpressionEmitter&) const;
    Value emitRtLoadI32Builtin(const ast::CallExpression&, IREmitter&, FunctionCodegenContext&,
                               const ExpressionEmitter&) const;
    Value emitRtStoreI32Builtin(const ast::CallExpression&, IREmitter&, FunctionCodegenContext&,
                                const ExpressionEmitter&) const;
    Value emitRtTrapBuiltin(const ast::CallExpression&, IREmitter&, FunctionCodegenContext&,
                            const ExpressionEmitter&) const;
    Value emitRtNullBuiltin(const ast::CallExpression&, IREmitter&, FunctionCodegenContext&,
                            const ExpressionEmitter&) const;
    Value emitRtPtrEqBuiltin(const ast::CallExpression&, IREmitter&, FunctionCodegenContext&,
                             const ExpressionEmitter&) const;
    Value emitRtHashBuiltin(const ast::CallExpression&, IREmitter&, FunctionCodegenContext&,
                            const ExpressionEmitter&) const;
    Value emitRtByteOffsetBuiltin(const ast::CallExpression&, IREmitter&, FunctionCodegenContext&,
                                  const ExpressionEmitter&) const;

    const MemoryEmitter& memory_;
    const OwnershipEmitter& ownership_;
  };

  class ExpressionEmitter {
  public:
    ExpressionEmitter(const MemoryEmitter& memory, const OwnershipEmitter& ownership,
                      const BuiltinEmitter& builtins, const StructEmitter& structs)
        : memory_(memory), ownership_(ownership), builtins_(builtins), structs_(structs) {}

    void setModule(const ModuleEmitter& module) { module_ = &module; }

    std::string generateCondition(const ast::Expression&, IREmitter&,
                                  FunctionCodegenContext&) const;
    Value generateRvalue(
        const ast::Expression&, IREmitter&, FunctionCodegenContext&,
        std::optional<Type> expectedType = std::nullopt,
        LLVMGenerator::OwnershipMode ownership = LLVMGenerator::OwnershipMode::Own) const;

  private:
    class ExpressionVisitor final : public internal::ExpressionOnlyVisitor {
    public:
      using internal::ExpressionOnlyVisitor::visit;
      ExpressionVisitor(const ExpressionEmitter&, IREmitter&, FunctionCodegenContext&,
                        std::optional<Type>, LLVMGenerator::OwnershipMode);
      Value result() const { return result_; }
      void visit(const ast::IntegerLiteral&) override;
      void visit(const ast::FloatLiteral&) override;
      void visit(const ast::StringLiteral&) override;
      void visit(const ast::BoolLiteral&) override;
      void visit(const ast::UnaryExpression&) override;
      void visit(const ast::CastExpression&) override;
      void visit(const ast::BinaryExpression&) override;
      void visit(const ast::IdentifierExpression&) override;
      void visit(const ast::CallExpression&) override;
      void visit(const ast::ArrayLiteral&) override;
      void visit(const ast::IndexExpression&) override;
      void visit(const ast::StructLiteral&) override;
      void visit(const ast::FieldAccessExpression&) override;

    private:
      const ExpressionEmitter& state_;
      IREmitter& emitter_;
      FunctionCodegenContext& context_;
      std::optional<Type> expectedType_;
      LLVMGenerator::OwnershipMode ownership_;
      Value result_{};
    };

    Value generateBinaryExpression(const ast::BinaryExpression&, IREmitter&,
                                   FunctionCodegenContext&) const;
    Value generateShortCircuitBinaryExpression(const ast::BinaryExpression&, IREmitter&,
                                               FunctionCodegenContext&) const;
    Value generateStringConcatExpression(const Value&, const Value&, IREmitter&,
                                         FunctionCodegenContext&) const;
    Value generateCollectionAddExpression(const Value&, const Value&, IREmitter&,
                                          FunctionCodegenContext&) const;
    Value generateArrayAddExpression(const Value&, const Value&, IREmitter&,
                                     FunctionCodegenContext&) const;
    Value generateSequenceAddExpression(const Value&, const Value&, IREmitter&,
                                        FunctionCodegenContext&) const;
    Value generateElementAddExpression(const Value&, const Value&, IREmitter&,
                                       FunctionCodegenContext&) const;
    Value generateComparisonExpression(const ast::BinaryExpression&, const Value&, const Value&,
                                       IREmitter&) const;
    Value generateNumericBinaryExpression(const ast::BinaryExpression&, const Value&, const Value&,
                                          IREmitter&, FunctionCodegenContext&) const;
    Value generateStringLiteral(const ast::StringLiteral&, IREmitter&,
                                FunctionCodegenContext&) const;
    Value generateCastExpression(const ast::CastExpression&, IREmitter&,
                                 FunctionCodegenContext&) const;
    Value generateArrayLiteral(const ast::ArrayLiteral&, IREmitter&, FunctionCodegenContext&,
                               const std::optional<Type>&) const;
    Value generateIndexExpression(
        const ast::IndexExpression&, IREmitter&, FunctionCodegenContext&,
        LLVMGenerator::OwnershipMode ownership = LLVMGenerator::OwnershipMode::Own) const;
    Value emitCheckedF64ToI32Cast(const Value&, IREmitter&, FunctionCodegenContext&) const;
    const ModuleEmitter& module() const { return *module_; }

    const MemoryEmitter& memory_;
    const OwnershipEmitter& ownership_;
    const BuiltinEmitter& builtins_;
    const StructEmitter& structs_;
    const ModuleEmitter* module_ = nullptr;
  };

  class PlaceEmitter {
  public:
    PlaceEmitter(const ExpressionEmitter& expressions, const MemoryEmitter& memory,
                 const StructEmitter& structs)
        : expressions_(expressions), memory_(memory), structs_(structs) {}

    LocalBinding generatePlace(const ast::Expression&, IREmitter&, FunctionCodegenContext&) const;

  private:
    class PlaceVisitor final : public ast::AstVisitor {
    public:
      PlaceVisitor(const PlaceEmitter&, IREmitter&, FunctionCodegenContext&);
      LocalBinding result() const { return result_; }
      void visit(const ast::IdentifierExpression&) override;
      void visit(const ast::IntegerLiteral&) override;
      void visit(const ast::FloatLiteral&) override;
      void visit(const ast::StringLiteral&) override;
      void visit(const ast::BoolLiteral&) override;
      void visit(const ast::UnaryExpression&) override;
      void visit(const ast::CastExpression&) override;
      void visit(const ast::BinaryExpression&) override;
      void visit(const ast::CallExpression&) override;
      void visit(const ast::ArrayLiteral&) override;
      void visit(const ast::IndexExpression&) override;
      void visit(const ast::StructLiteral&) override;
      void visit(const ast::FieldAccessExpression&) override;
      void visit(const ast::ReturnStatement&) override;
      void visit(const ast::LetStatement&) override;
      void visit(const ast::IfStatement&) override;
      void visit(const ast::WhileStatement&) override;
      void visit(const ast::AssignmentStatement&) override;
      void visit(const ast::ExpressionStatement&) override;

    private:
      const PlaceEmitter& state_;
      IREmitter& emitter_;
      FunctionCodegenContext& context_;
      LocalBinding result_{};
    };

    const ExpressionEmitter& expressions_;
    const MemoryEmitter& memory_;
    const StructEmitter& structs_;
  };

  class StatementEmitter {
  public:
    StatementEmitter(const ExpressionEmitter& expressions, const PlaceEmitter& places,
                     const OwnershipEmitter& ownership, const MemoryEmitter& memory)
        : expressions_(expressions), places_(places), ownership_(ownership), memory_(memory) {}

    void setModule(const ModuleEmitter& module) { module_ = &module; }

    bool generateStatements(const std::vector<std::unique_ptr<ast::Statement>>&, IREmitter&,
                            FunctionCodegenContext&, Type) const;
    bool generateStatement(const ast::Statement&, IREmitter&, FunctionCodegenContext&, Type) const;

  private:
    class StatementVisitor final : public internal::StatementOnlyVisitor {
    public:
      using internal::StatementOnlyVisitor::visit;
      StatementVisitor(const StatementEmitter&, IREmitter&, FunctionCodegenContext&, Type);
      bool returned() const { return returned_; }
      void visit(const ast::ReturnStatement&) override;
      void visit(const ast::LetStatement&) override;
      void visit(const ast::IfStatement&) override;
      void visit(const ast::WhileStatement&) override;
      void visit(const ast::AssignmentStatement&) override;
      void visit(const ast::ExpressionStatement&) override;

    private:
      // Ends a branch of an `if` that did not return: drops the block's locals, then jumps to
      // `endLabel`.
      void leaveIfBlock(const std::string& endLabel);

      const StatementEmitter& state_;
      IREmitter& emitter_;
      FunctionCodegenContext& context_;
      Type expectedReturnType_;
      bool returned_ = false;
    };

    void assignContainerIndex(const ast::IndexExpression&, const ast::Expression&, IREmitter&,
                              FunctionCodegenContext&) const;
    const ModuleEmitter& module() const { return *module_; }

    const ExpressionEmitter& expressions_;
    const PlaceEmitter& places_;
    const OwnershipEmitter& ownership_;
    const MemoryEmitter& memory_;
    const ModuleEmitter* module_ = nullptr;
  };

  class ModuleEmitter {
  public:
    ModuleEmitter(const StatementEmitter& statements, const MemoryEmitter& memory,
                  const OwnershipEmitter& ownership, const StructEmitter& structs)
        : statements_(statements), memory_(memory), ownership_(ownership), structs_(structs) {}

    // The last argument is null when no debug info was asked for.
    std::string generateModule(const ast::Module&,
                               const std::unordered_map<std::string, std::vector<Type>>&,
                               const std::unordered_map<std::string, std::vector<Type>>&,
                               const DebugInfoOptions*) const;
    Value emitDefaultValue(const Type&, IREmitter&, FunctionCodegenContext&) const;
    void emitDefaultStore(const Type&, const std::string&, IREmitter&,
                          FunctionCodegenContext&) const;
    HashTable<std::string, FunctionBinding>
    collectFunctionBindings(const ast::Module&) const;

  private:
    std::string generateFunction(const ast::Function&, ModuleCodegenContext&) const;
    std::string modulePreamble() const;
    std::string defaultIRValue(const Type&) const;

    const StatementEmitter& statements_;
    const MemoryEmitter& memory_;
    const OwnershipEmitter& ownership_;
    const StructEmitter& structs_;
  };

} // namespace noria::codegen_detail

namespace noria {

  class LLVMGenerator::Impl {
  public:
    std::unordered_map<std::string, std::vector<Type>> functionSpecializationTypeArgs;
    std::unordered_map<std::string, std::vector<Type>> structSpecializationTypeArgs;
    std::optional<DebugInfoOptions> debugInfo;
    codegen_detail::MemoryEmitter memory;
    codegen_detail::StructEmitter structs;
    codegen_detail::OwnershipEmitter ownership{memory, structs};
    codegen_detail::BuiltinEmitter builtins{memory, ownership};
    codegen_detail::ExpressionEmitter expressions{memory, ownership, builtins, structs};
    codegen_detail::PlaceEmitter places{expressions, memory, structs};
    codegen_detail::StatementEmitter statements{expressions, places, ownership, memory};
    codegen_detail::ModuleEmitter module{statements, memory, ownership, structs};

    Impl() {
      expressions.setModule(module);
      statements.setModule(module);
    }
  };

} // namespace noria
