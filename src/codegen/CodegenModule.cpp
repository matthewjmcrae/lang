#include "CodegenInternal.hpp"

#include "noria/Diagnostic.hpp"
#include "noria/Runtime.hpp"
#include "noria/SemanticTables.hpp"

#include <sstream>
#include <string>
#include <string_view>
#include <unordered_map>
#include <utility>

namespace noria::codegen_detail {

  std::string ModuleEmitter::generateModule(
      const ast::Module& module,
      const std::unordered_map<std::string, std::vector<Type>>& functionTypeArgs,
      const std::unordered_map<std::string, std::vector<Type>>& structTypeArgs,
      TestMode testMode) const {
    ModuleCodegenContext context(functionTypeArgs, structTypeArgs);
    context.functions = collectFunctionBindings(module);
    context.structs = structs_.collectStructLayouts(module);

    const bool runTests = testMode == TestMode::Run;
    if (runTests) {
      context.globals << testFailedFlag << " = internal global i1 false\n";
      context.globals << testInvalidInputFlag << " = internal global i1 false\n";
      // The runner flushes stdout after each line so a trap in a later test cannot lose it.
      context.globals << "declare i32 @fflush(ptr)\n";
    }

    std::ostringstream functions;
    for (const auto& function : module.functions) {
      if (!function.typeParams.empty()) {
        continue;
      }
      // The test runner is the entry point; the type checker guarantees no test reaches `main`.
      if (runTests && function.name == "main" && !function.test) {
        continue;
      }
      functions << generateFunction(function, context) << "\n";
    }
    if (runTests) {
      functions << generateTestRunner(module, context) << "\n";
    }

    return modulePreamble() + structs_.emitStructTypeDefinitions(module) + context.globals.str() +
           functions.str();
  }

  // `main` for `noria test`: runs every test in source order, prints one line per test and a
  // summary, and returns 1 if any test failed.
  std::string ModuleEmitter::generateTestRunner(const ast::Module& module,
                                                ModuleCodegenContext& moduleContext) const {
    FunctionCodegenContext context(moduleContext, "main");
    std::ostringstream out;
    IREmitter emitter(out);
    out << "define i32 @main() {\n";
    out << "entry:\n";

    const std::string flag(testFailedFlag);
    std::string failedCount = "0";
    uint32_t testCount = 0;
    for (const auto& function : module.functions) {
      if (!function.test) {
        continue;
      }
      ++testCount;
      const std::string& name = function.test->name;

      emitter.line("store i1 false, ptr " + flag);
      emitter.line("call void @" + function.name + "()");
      const std::string failed = emitter.freshTemp();
      emitter.line(failed + " = load i1, ptr " + flag);

      const std::string okLine = memory_.emitCStringPointer("test " + name + " ... ok\n", emitter,
                                                            context);
      const std::string failedLine = memory_.emitCStringPointer(
          "test " + name + " ... FAILED\n", emitter, context);
      const std::string line = emitter.freshTemp();
      emitter.line(line + " = select i1 " + failed + ", ptr " + failedLine + ", ptr " + okLine);
      const std::string formatPointer = emitter.freshTemp();
      emitter.line(formatPointer +
                   " = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0");
      emitter.line("call i32 (ptr, ...) @printf(ptr " + formatPointer + ", ptr " + line + ")");
      emitter.line("call i32 @fflush(ptr null)");

      const std::string failedAsInt = emitter.freshTemp();
      emitter.line(failedAsInt + " = zext i1 " + failed + " to i32");
      const std::string nextFailedCount = emitter.freshTemp();
      emitter.line(nextFailedCount + " = add i32 " + failedCount + ", " + failedAsInt);
      failedCount = nextFailedCount;
    }

    const std::string passedCount = emitter.freshTemp();
    emitter.line(passedCount + " = sub i32 " + std::to_string(testCount) + ", " + failedCount);
    const std::string summaryFormat =
        memory_.emitCStringPointer("%d passed; %d failed\n", emitter, context);
    emitter.line("call i32 (ptr, ...) @printf(ptr " + summaryFormat + ", i32 " + passedCount +
                 ", i32 " + failedCount + ")");
    const std::string anyFailed = emitter.freshTemp();
    emitter.line(anyFailed + " = icmp ne i32 " + failedCount + ", 0");
    const std::string exitCode = emitter.freshTemp();
    emitter.line(exitCode + " = zext i1 " + anyFailed + " to i32");
    emitter.line("ret i32 " + exitCode);

    out << "}\n";
    return out.str();
  }

  std::string ModuleEmitter::modulePreamble() const {
    std::string preamble;

    const std::string triple = runtime::targetTriple();
    if (!triple.empty()) {
      preamble += "target triple = \"" + triple + "\"\n";
      preamble += "target datalayout = \"" + runtime::targetDataLayout() + "\"\n";
    }

    for (const std::string_view declaration : runtime::runtimeDeclarations) {
      preamble += declaration;
    }

    for (const std::string_view global : runtime::runtimeGlobals) {
      preamble += global;
    }

    preamble += "\n";
    preamble += runtime::runtimeDefinitions;
    const std::string_view trapDefinition = runtime::runtimeTrapDefinition();
    if (!trapDefinition.empty()) {
      preamble += trapDefinition;
    }
    return preamble;
  }

  std::string ModuleEmitter::defaultIRValue(const Type& type) const {
    if (type == Type::boolean()) {
      return "false";
    }
    if (type == Type::f64()) {
      return "0.0";
    }
    if (type.kind() == TypeKind::I32) {
      return "0";
    }
    if (type.kind() == TypeKind::RawPtr) {
      return "null";
    }
    throw CompileError("codegen: type '" + type.name() + "' has no constant default IR value");
  }

  Value ModuleEmitter::emitDefaultValue(const Type& type, IREmitter& emitter,
                                        FunctionCodegenContext& context) const {
    Value value;
    if (type.kind() == TypeKind::Str) {
      value = Value{memory_.emitCStringPointer("", emitter, context), Type::str(), false};
    } else if (type.kind() == TypeKind::Array) {
      const std::string base = memory_.emitCheckedMalloc("8", emitter, context);
      emitter.line("store i64 0, ptr " + base);
      value = Value{base, type, true};
    } else if (type.kind() == TypeKind::Struct) {
      if (const std::optional<StandardContainer> container =
              standardContainerKindFromStructName(type.structName())) {
        const std::vector<Type> typeArgs = specializedStructTypeArgs(type, context);
        std::vector<Value> samples;
        if (*container == StandardContainer::Dictionary) {
          if (typeArgs.size() < 2) {
            throw CompileError("codegen: dictionary default is missing type arguments");
          }
          samples.push_back(emitDefaultValue(typeArgs[0], emitter, context));
          samples.push_back(emitDefaultValue(typeArgs[1], emitter, context));
        } else {
          if (typeArgs.empty()) {
            throw CompileError("codegen: container default is missing type arguments");
          }
          samples.push_back(emitDefaultValue(typeArgs[0], emitter, context));
        }
        value = emitStandardContainerCall(*container, ContainerOperation::New, typeArgs, samples,
                                          emitter, context);
      } else {
        const std::string slot = emitter.freshTemp();
        emitter.emitAlloca(type, slot);
        emitDefaultStore(type, slot, emitter, context);
        const std::string result = emitter.freshTemp();
        emitter.emitLoad(type, slot, result);
        value = Value{result, type};
      }
    } else {
      value = Value{defaultIRValue(type), type};
    }

    value.owned = ownership_.typeNeedsDrop(type, context);
    return value;
  }

  void ModuleEmitter::emitDefaultStore(const Type& type, const std::string& slot,
                                       IREmitter& emitter, FunctionCodegenContext& context) const {
    if (type.kind() == TypeKind::Struct) {
      if (standardContainerKindFromStructName(type.structName())) {
        const Value value = emitDefaultValue(type, emitter, context);
        emitter.emitStore(type, value.text, slot);
        return;
      }

      const StructLayout& layout = structs_.lookupStructLayout(context, type);
      for (std::size_t index{}; index < layout.fieldTypes.size(); ++index) {
        const std::string fieldPointer =
            structs_.emitStructFieldPointer(type, slot, index, emitter);
        emitDefaultStore(layout.fieldTypes[index], fieldPointer, emitter, context);
      }
      return;
    }

    const Value value = emitDefaultValue(type, emitter, context);
    emitter.emitStore(type, value.text, slot);
  }

  // `return INVALID_INPUT;`, and the early return of a `?` call. The flag travels with the
  // return type's default value, so the caller always receives a value it can use and drop.
  void ModuleEmitter::emitInvalidInputReturn(IREmitter& emitter,
                                             FunctionCodegenContext& context) const {
    ownership_.emitDropScopes(context.scopes, emitter, context);
    std::string value;
    if (context.returnType != Type::voidType()) {
      value = emitDefaultValue(context.returnType, emitter, context).text;
    }
    emitFunctionReturn(emitter, context, value, true);
  }

  HashTable<std::string, FunctionBinding>
  ModuleEmitter::collectFunctionBindings(const ast::Module& module) const {
    HashTable<std::string, FunctionBinding> functions;

    for (const auto& function : module.functions) {
      if (!function.typeParams.empty()) {
        continue;
      }

      FunctionBinding binding;
      if (!function.returnType) {
        throw CompileError("codegen: function '" + function.name +
                           "' has an unresolved return type");
      }
      binding.returnType = *function.returnType;
      binding.canReturnInvalidInput = function.canReturnInvalidInput;
      for (const auto& parameter : function.parameters) {
        binding.parameterTypes.push_back(parameter.type);
      }
      functions.emplace(function.name, std::move(binding));
    }

    return functions;
  }

  std::string ModuleEmitter::generateFunction(const ast::Function& function,
                                              ModuleCodegenContext& moduleContext) const {
    FunctionCodegenContext context(moduleContext, function.name);
    if (!function.returnType) {
      throw CompileError("codegen: function '" + function.name + "' has an unresolved return type");
    }
    const Type returnType = *function.returnType;
    context.returnType = returnType;
    context.canReturnInvalidInput = function.canReturnInvalidInput;
    if (function.test) {
      context.testTarget = function.test->target;
    }

    std::ostringstream out;
    IREmitter emitter(out);
    out << "define " << llvmReturnType(returnType, function.canReturnInvalidInput) << " @"
        << function.name << "(";
    for (std::size_t index{}; index < function.parameters.size(); ++index) {
      const auto& parameter = function.parameters[index];
      const Type parameterType = parameter.type;

      if (index != 0) {
        out << ", ";
      }

      out << LLVMType(parameterType) << " %" << parameter.name << ".param";
    }
    out << ") {\n";
    out << "entry:\n";

    context.scopes.emplace_back();


    for (const auto& parameter : function.parameters) {
      const Type parameterType = parameter.type;
      const bool needsDrop = ownership_.typeNeedsDrop(parameterType, context);

      const std::string slot = "%" + parameter.name;
      LocalBinding binding{slot, parameterType, false, {}};

      if (needsDrop) {
        binding.ownedSlot = "%" + parameter.name + ".owned";
        emitter.emitAlloca(Type::boolean(), binding.ownedSlot);
      }

      emitter.emitAlloca(parameterType, slot);

      if (!context.declareLocal(
            parameter.name,
            std::move(binding),
            ownership_.typeNeedsDrop(parameterType, context))) {
        throw CompileError("codegen: duplicate parameter '" + parameter.name + "'");
      }

      Value parameterValue{
        "%" + parameter.name + ".param",
        parameterType,
        false,
      };

      const bool copyManagedStruct = needsDrop && parameterType.kind() == TypeKind::Struct && !standardContainerKindFromStructName(parameterType.structName());

      if (copyManagedStruct) {
        parameterValue = ownership_.emitCloneValue(parameterValue, emitter, context);
      }

      const LocalBinding& local = context.lookupLocal(parameter.name);
      ownership_.emitStoreManagedLocal(local, parameterValue, emitter);
    }

    const bool emittedReturn =
    statements_.generateStatements(function.body, emitter, context, returnType);

    if (!emittedReturn) {
      throw CompileError(
          "codegen: function '" + function.name +
          "' reached code generation without an explicit return");
    }

    out << "}\n";
    return out.str();
  }

} // namespace noria::codegen_detail
