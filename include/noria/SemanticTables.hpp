#pragma once

#include "noria/Ast.hpp"
#include "noria/Constraints.hpp"
#include "noria/HashTable.hpp"
#include "noria/Types.hpp"

#include <array>
#include <cstddef>
#include <limits>
#include <optional>
#include <stdint.h>
#include <string>
#include <string_view>
#include <type_traits>
#include <unordered_map>
#include <vector>

namespace noria {

  namespace {
    constexpr std::size_t NUM_BINARY_OPS = 18;
    constexpr std::size_t NUM_UNARY_OPS = 3;
    constexpr std::size_t NUM_TYPE_KINDS = 14;
    constexpr std::size_t NUM_IMPLEMENTATION_TAGS = 4;
    constexpr std::size_t NUM_REQUIRED_OPERATIONS = 3;
  } // namespace

  template <typename Enum>
  struct EnumHash {
    static_assert(std::is_enum_v<Enum>);

    std::size_t operator()(Enum value) const {
      return static_cast<std::size_t>(std::underlying_type_t<Enum>(value));
    }
  };

  // Names of specializations are mangled as "<template>$<type args>", e.g. "pair$s.i32$s.i32".
  inline constexpr char mangledNameSeparator = '$';

  inline bool isMangledName(std::string_view name) {
    return name.find(mangledNameSeparator) != std::string_view::npos;
  }

  // The template a mangled specialization name was made from; any other name is returned as is.
  inline std::string_view templateNameOf(std::string_view mangled) {
    return mangled.substr(0, mangled.find(mangledNameSeparator));
  }

  // Module paths are "::"-separated; everything under "std" is the standard library.
  inline bool isStdlibModule(std::string_view modulePath) {
    return modulePath.starts_with("std::");
  }

  inline constexpr std::string_view hiddenNamePrefix = "__noria_";

  // The compiler-internal name of a stdlib function (empty stays empty).
  inline std::string hiddenName(std::string_view sourceName) {
    if (sourceName.empty()) {
      return {};
    }
    return std::string(hiddenNamePrefix).append(sourceName);
  }

  enum class BinaryTypeCheckRule {
    Logical,
    Numeric,
    Integer,
    OrderedComparison,
    Equality,
  };

  enum class IntegerSafetyRule {
    None,
    DivisionOrRemainder, // Divisor must be nonzero; a signed MIN / -1 must not overflow.
    ShiftCount,
  };

  enum class UnaryTypeCheckRule {
    Numeric,
    Boolean,
    Integer,
  };

  enum class UnaryCodegenRule {
    Negate,
    LogicalNot,
    BitNot,
  };

  struct BinaryOperatorInfo {
    std::string_view symbol;
    BinaryTypeCheckRule typeCheckRule;
    bool shortCircuit = false;
    bool comparison = false;
    std::string_view LLVMIntegerInstruction; // Signed integers.
    std::string_view LLVMUnsignedIntegerInstruction;
    std::string_view LLVMFloatInstruction;
    std::string_view LLVMIntegerPredicate; // Signed integers and bool.
    std::string_view LLVMUnsignedIntegerPredicate;
    std::string_view LLVMFloatPredicate;
    IntegerSafetyRule integerSafetyRule = IntegerSafetyRule::None;
  };

  struct UnaryOperatorInfo {
    std::string_view symbol;
    UnaryTypeCheckRule typeCheckRule;
    UnaryCodegenRule codegenRule;
  };

  // The width and signedness of an integer type: the rules that differ between integer types
  // depend only on these.
  struct IntegerTypeInfo {
    uint32_t bitWidth;
    bool isSigned;
  };

  struct TypeKindInfo {
    std::string_view displayName;
    std::string_view LLVMName;
    std::string_view mangleAtom;
    std::optional<std::size_t> runtimeElementSize;
    std::optional<IntegerTypeInfo> integer; // Set only for integer types.
  };

  struct ImplementationTagInfo {
    std::string_view name;
    std::vector<RequiredOperation> requiredOperations;
  };

  struct RequiredOperationInfo {
    std::string_view name;
    std::vector<TypeKind> supportedTypeKinds;
  };

  enum class ContainerOperation {
    New,
    Get,
    Set,
    Contains,
    Insert,
    Drop,
    Clone,
  };

  struct StandardContainerInfo {
    StandardContainer kind;
    std::string_view structName;
    std::string_view modulePath;
    std::size_t typeArgumentCount; // Includes the implementation-tag argument.
    ImplementationTag defaultImplementation;
  };

  inline const std::vector<StandardContainerInfo>& standardContainerTable() {
    static const std::vector<StandardContainerInfo> table = {
        {StandardContainer::Sequence, "sequence", "std::sequence", 2, ImplementationTag::Arr},
        {StandardContainer::Dictionary, "dictionary", "std::dictionary", 3,
         ImplementationTag::Hashmap},
        {StandardContainer::Set, "set", "std::set", 2, ImplementationTag::Hashmap},
    };
    return table;
  }

  inline const StandardContainerInfo* standardContainerInfo(std::string_view modulePath,
                                                             std::string_view structName) {
    for (const StandardContainerInfo& info : standardContainerTable()) {
      if (info.modulePath == modulePath && info.structName == structName) {
        return &info;
      }
    }
    return nullptr;
  }

  inline std::string_view containerOperationSourceName(StandardContainer container,
                                                       ContainerOperation operation) {
    switch (container) {
    case StandardContainer::Sequence:
      switch (operation) {
      case ContainerOperation::New: return "sequence_new";
      case ContainerOperation::Get: return "sequence_get";
      case ContainerOperation::Set: return "sequence_set";
      case ContainerOperation::Drop: return "sequence_drop";
      case ContainerOperation::Clone: return "sequence_clone";
      default: return "";
      }
    case StandardContainer::Dictionary:
      switch (operation) {
      case ContainerOperation::New: return "dictionary_new";
      case ContainerOperation::Get: return "dictionary_get";
      case ContainerOperation::Contains: return "dictionary_contains";
      case ContainerOperation::Insert: return "dictionary_insert";
      case ContainerOperation::Drop: return "dictionary_drop";
      case ContainerOperation::Clone: return "dictionary_clone";
      default: return "";
      }
    case StandardContainer::Set:
      switch (operation) {
      case ContainerOperation::New: return "set_new";
      case ContainerOperation::Contains: return "set_contains";
      case ContainerOperation::Drop: return "set_drop";
      case ContainerOperation::Clone: return "set_clone";
      default: return "";
      }
    }
    return "";
  }

  // Returns a view into a table built once on first use, so callers pay no allocation. Empty for
  // an operation the container does not have.
  inline std::string_view containerOperationHiddenName(StandardContainer container,
                                                       ContainerOperation operation) {
    // Keep in step with the last enumerator of each enum (Set and Clone).
    constexpr std::size_t containerCount = static_cast<std::size_t>(StandardContainer::Set) + 1;
    constexpr std::size_t operationCount = static_cast<std::size_t>(ContainerOperation::Clone) + 1;
    static const std::array<std::string, containerCount * operationCount> names = [] {
      std::array<std::string, containerCount * operationCount> table;
      for (std::size_t c = 0; c < containerCount; ++c) {
        for (std::size_t o = 0; o < operationCount; ++o) {
          table[c * operationCount + o] =
              hiddenName(containerOperationSourceName(static_cast<StandardContainer>(c),
                                                      static_cast<ContainerOperation>(o)));
        }
      }
      return table;
    }();
    return names[static_cast<std::size_t>(container) * operationCount +
                 static_cast<std::size_t>(operation)];
  }

  // Indexed by the enumerator's value: entries must stay in declaration order.
  inline const std::array<BinaryOperatorInfo, NUM_BINARY_OPS>& binaryOperatorTable() {
    static const std::array<BinaryOperatorInfo, NUM_BINARY_OPS> table = {{
        {"+", BinaryTypeCheckRule::Numeric, false, false, "add", "add", "fadd", "", "", ""},
        {"-", BinaryTypeCheckRule::Numeric, false, false, "sub", "sub", "fsub", "", "", ""},
        {"*", BinaryTypeCheckRule::Numeric, false, false, "mul", "mul", "fmul", "", "", ""},
        {"/", BinaryTypeCheckRule::Numeric, false, false, "sdiv", "udiv", "fdiv", "", "", "",
         IntegerSafetyRule::DivisionOrRemainder},
        {"%", BinaryTypeCheckRule::Integer, false, false, "srem", "urem", "", "", "", "",
         IntegerSafetyRule::DivisionOrRemainder},
        {"&&", BinaryTypeCheckRule::Logical, true, false, "", "", "", "", "", ""},
        {"||", BinaryTypeCheckRule::Logical, true, false, "", "", "", "", "", ""},
        {"&", BinaryTypeCheckRule::Integer, false, false, "and", "and", "", "", "", ""},
        {"|", BinaryTypeCheckRule::Integer, false, false, "or", "or", "", "", "", ""},
        {"^", BinaryTypeCheckRule::Integer, false, false, "xor", "xor", "", "", "", ""},
        {"<<", BinaryTypeCheckRule::Integer, false, false, "shl", "shl", "", "", "", "",
         IntegerSafetyRule::ShiftCount},
        {">>", BinaryTypeCheckRule::Integer, false, false, "ashr", "lshr", "", "", "", "",
         IntegerSafetyRule::ShiftCount},
        {"<", BinaryTypeCheckRule::OrderedComparison, false, true, "", "", "", "slt", "ult",
         "olt"},
        {"<=", BinaryTypeCheckRule::OrderedComparison, false, true, "", "", "", "sle", "ule",
         "ole"},
        {">", BinaryTypeCheckRule::OrderedComparison, false, true, "", "", "", "sgt", "ugt",
         "ogt"},
        {">=", BinaryTypeCheckRule::OrderedComparison, false, true, "", "", "", "sge", "uge",
         "oge"},
        {"==", BinaryTypeCheckRule::Equality, false, true, "", "", "", "eq", "eq", "oeq"},
        {"!=", BinaryTypeCheckRule::Equality, false, true, "", "", "", "ne", "ne", "une"},
    }};
    return table;
  }

  inline const BinaryOperatorInfo* binaryOperatorInfo(ast::BinaryOperator op) {
    const auto& table = binaryOperatorTable();
    const auto index = static_cast<std::size_t>(op);
    return index < table.size() ? &table[index] : nullptr;
  }

  inline const HashTable<std::string_view, ast::BinaryOperator>& binaryOperatorSymbolTable() {
    static const HashTable<std::string_view, ast::BinaryOperator> table = {
        {"+", ast::BinaryOperator::Add},           {"-", ast::BinaryOperator::Subtract},
        {"*", ast::BinaryOperator::Multiply},      {"/", ast::BinaryOperator::Divide},
        {"%", ast::BinaryOperator::Modulo},        {"&&", ast::BinaryOperator::And},
        {"||", ast::BinaryOperator::Or},           {"&", ast::BinaryOperator::BitAnd},
        {"|", ast::BinaryOperator::BitOr},         {"^", ast::BinaryOperator::BitXor},
        {"<<", ast::BinaryOperator::Shl},          {">>", ast::BinaryOperator::Shr},
        {"<", ast::BinaryOperator::Less},          {"<=", ast::BinaryOperator::LessEqual},
        {">", ast::BinaryOperator::Greater},       {">=", ast::BinaryOperator::GreaterEqual},
        {"==", ast::BinaryOperator::Equal},        {"!=", ast::BinaryOperator::NotEqual},
    };
    return table;
  }

  inline std::optional<ast::BinaryOperator> binaryOperatorFromSymbol(std::string_view symbol) {
    const auto& table = binaryOperatorSymbolTable();
    const auto entry = table.find(symbol);
    if (entry != table.end()) {
      return entry->second;
    }
    return std::nullopt;
  }

  inline const std::array<UnaryOperatorInfo, NUM_UNARY_OPS>& unaryOperatorTable() {
    static const std::array<UnaryOperatorInfo, NUM_UNARY_OPS> table = {{
        {"-", UnaryTypeCheckRule::Numeric, UnaryCodegenRule::Negate},
        {"!", UnaryTypeCheckRule::Boolean, UnaryCodegenRule::LogicalNot},
        {"~", UnaryTypeCheckRule::Integer, UnaryCodegenRule::BitNot},
    }};
    return table;
  }

  inline const UnaryOperatorInfo* unaryOperatorInfo(ast::UnaryOperator op) {
    const auto& table = unaryOperatorTable();
    const auto index = static_cast<std::size_t>(op);
    return index < table.size() ? &table[index] : nullptr;
  }

  inline const HashTable<std::string_view, ast::UnaryOperator>& unaryOperatorSymbolTable() {
    static const HashTable<std::string_view, ast::UnaryOperator> table = {
        {"-", ast::UnaryOperator::Negate},
        {"!", ast::UnaryOperator::Not},
        {"~", ast::UnaryOperator::BitNot},
    };
    return table;
  }

  inline std::optional<ast::UnaryOperator> unaryOperatorFromSymbol(std::string_view symbol) {
    const auto& table = unaryOperatorSymbolTable();
    const auto entry = table.find(symbol);
    if (entry != table.end()) {
      return entry->second;
    }
    return std::nullopt;
  }

  inline const std::array<TypeKindInfo, NUM_TYPE_KINDS>& typeKindTable() {
    static const std::array<TypeKindInfo, NUM_TYPE_KINDS> table = {{
        {"i32", "i32", "s.i32", 4, IntegerTypeInfo{32, true}},
        {"ui8", "i8", "s.ui8", 1, IntegerTypeInfo{8, false}},
        {"ui16", "i16", "s.ui16", 2, IntegerTypeInfo{16, false}},
        {"ui32", "i32", "s.ui32", 4, IntegerTypeInfo{32, false}},
        {"ui64", "i64", "s.ui64", 8, IntegerTypeInfo{64, false}},
        {"f64", "double", "s.f64", 8, std::nullopt},
        {"bool", "i1", "s.bool", 1, std::nullopt},
        {"str", "ptr", "s.str", 8, std::nullopt},
        {"", "ptr", "", 8, std::nullopt},
        {"", "", "", std::nullopt, std::nullopt},
        {"", "", "", std::nullopt, std::nullopt},
        {"", "", "", std::nullopt, std::nullopt},
        {"__rt_ptr", "ptr", "s.rt_ptr", 8, std::nullopt},
        {"void", "void", "s.void", std::nullopt, std::nullopt},
    }};
    return table;
  }

  inline const TypeKindInfo* typeKindInfo(TypeKind kind) {
    const auto& table = typeKindTable();
    const auto index = static_cast<std::size_t>(kind);
    return index < table.size() ? &table[index] : nullptr;
  }

  // Null when the type is not an integer.
  inline const IntegerTypeInfo* integerTypeInfo(const Type& type) {
    const TypeKindInfo* info = typeKindInfo(type.kind());
    return info != nullptr && info->integer ? &*info->integer : nullptr;
  }

  inline bool isIntegerType(const Type& type) {
    return integerTypeInfo(type) != nullptr;
  }

  inline bool isUnsignedIntegerType(const Type& type) {
    const IntegerTypeInfo* integer = integerTypeInfo(type);
    return integer != nullptr && !integer->isSigned;
  }

  inline uint64_t integerMaxValue(const IntegerTypeInfo& integer) {
    const uint32_t valueBits = integer.isSigned ? integer.bitWidth - 1 : integer.bitWidth;
    return valueBits == 64 ? std::numeric_limits<uint64_t>::max()
                           : (uint64_t{1} << valueBits) - 1;
  }

  inline bool integerLiteralFits(const ast::IntegerLiteral& literal,
                                 const IntegerTypeInfo& integer) {
    if (literal.negative) {
      // A signed type reaches one further below zero than above it. A signed maximum is below
      // 2^63, so adding one cannot wrap.
      return integer.isSigned && literal.magnitude <= integerMaxValue(integer) + 1;
    }
    return literal.magnitude <= integerMaxValue(integer);
  }

  // An integer literal has the type it is expected to have when that is an integer type, and is
  // i32 otherwise. The type checker and codegen both call this, so they give every literal the
  // same type.
  inline Type integerLiteralType(const std::optional<Type>& expectedType) {
    if (expectedType && isIntegerType(*expectedType)) {
      return *expectedType;
    }
    return Type::i32();
  }

  // How an expected integer type reaches the integer literals inside an operator expression.
  // The type checker and codegen both follow these rules, in the same order.

  // An arithmetic or bitwise result has its operands' type, so an expected integer type for the
  // whole expression is expected of each operand. A comparison's result type says nothing about
  // its operands.
  inline std::optional<Type> integerOperandHint(const BinaryOperatorInfo& info,
                                                const std::optional<Type>& expectedType) {
    const bool resultHasOperandType = info.typeCheckRule == BinaryTypeCheckRule::Numeric ||
                                      info.typeCheckRule == BinaryTypeCheckRule::Integer;
    if (resultHasOperandType && expectedType && isIntegerType(*expectedType)) {
      return expectedType;
    }
    return std::nullopt;
  }

  // Negation and bitwise not give their operand's type.
  inline std::optional<Type> integerOperandHint(const UnaryOperatorInfo& info,
                                                const std::optional<Type>& expectedType) {
    if (info.typeCheckRule != UnaryTypeCheckRule::Boolean && expectedType &&
        isIntegerType(*expectedType)) {
      return expectedType;
    }
    return std::nullopt;
  }

  // The operand checked second takes an integer type from the one checked first, so the literal
  // in `x + 1` has x's type.
  inline std::optional<Type> integerPeerHint(const Type& firstOperand,
                                             const std::optional<Type>& operandHint) {
    if (isIntegerType(firstOperand)) {
      return firstOperand;
    }
    return operandHint;
  }

  // A cast converts from its operand's own type, so only a literal operand takes the target type:
  // `4000000000 as ui32` is range-checked as a ui32, not as an i32.
  inline std::optional<Type> castOperandHint(const ast::CastExpression& cast) {
    if (dynamic_cast<const ast::IntegerLiteral*>(cast.expression.get()) != nullptr &&
        isIntegerType(cast.targetType)) {
      return cast.targetType;
    }
    return std::nullopt;
  }

  // A dictionary or set key that is an integer literal takes the key type, as an argument does.
  // A sequence index is always i32, which a literal is anyway.
  inline std::optional<Type> containerKeyHint(StandardContainer container,
                                              const Type& containerType) {
    if (container == StandardContainer::Sequence) {
      return std::nullopt;
    }
    const Type& key = containerType.typeArguments().front();
    if (isIntegerType(key)) {
      return key;
    }
    return std::nullopt;
  }

  // The same hint for an index the type checker has resolved to a standard container.
  inline std::optional<Type> containerKeyHint(const ast::IndexExpression& index) {
    if (!index.standardContainer) {
      return std::nullopt;
    }
    return containerKeyHint(index.standardContainer->first, index.standardContainer->second);
  }

  // A lone integer literal on the left is checked after the right operand, so `1 + x` works like
  // `x + 1`. A literal emits no instructions, so codegen still evaluates in source order.
  inline bool rightOperandFirst(const ast::BinaryExpression& binary) {
    return dynamic_cast<const ast::IntegerLiteral*>(binary.left.get()) != nullptr &&
           dynamic_cast<const ast::IntegerLiteral*>(binary.right.get()) == nullptr;
  }

  inline const std::array<ImplementationTagInfo, NUM_IMPLEMENTATION_TAGS>&
  implementationTagTable() {
    static const std::array<ImplementationTagInfo, NUM_IMPLEMENTATION_TAGS> table = {{
        {"arr", {}},
        {"list", {}},
        {"bst", {RequiredOperation::LessThan, RequiredOperation::Equality}},
        {"hashmap", {RequiredOperation::Equality, RequiredOperation::Hash}},
    }};
    return table;
  }

  inline const ImplementationTagInfo* implementationTagInfo(ImplementationTag tag) {
    const auto& table = implementationTagTable();
    const auto index = static_cast<std::size_t>(tag);
    return index < table.size() ? &table[index] : nullptr;
  }

  inline const HashTable<std::string_view, ImplementationTag>& implementationTagNameTable() {
    static const HashTable<std::string_view, ImplementationTag> table = {
        {"arr", ImplementationTag::Arr},
        {"list", ImplementationTag::List},
        {"bst", ImplementationTag::Bst},
        {"hashmap", ImplementationTag::Hashmap},
        {"hashset", ImplementationTag::Hashmap}
    };
    return table;
  }

  inline std::optional<StandardContainer>
  standardContainerKindFromStructName(std::string_view name) {
    const std::string_view base = templateNameOf(name);
    for (const StandardContainerInfo& info : standardContainerTable()) {
      if (base == info.structName) {
        return info.kind;
      }
    }
    return std::nullopt;
  }

  inline const std::array<RequiredOperationInfo, NUM_REQUIRED_OPERATIONS>&
  requiredOperationTable() {
    static const std::array<RequiredOperationInfo, NUM_REQUIRED_OPERATIONS> table = {{
        {"<",
         {TypeKind::I32, TypeKind::UI8, TypeKind::UI16, TypeKind::UI32, TypeKind::UI64,
          TypeKind::F64}},
        {"==",
         {TypeKind::I32, TypeKind::UI8, TypeKind::UI16, TypeKind::UI32, TypeKind::UI64,
          TypeKind::F64, TypeKind::Bool, TypeKind::Str}},
        {"hash",
         {TypeKind::I32, TypeKind::UI8, TypeKind::UI16, TypeKind::UI32, TypeKind::UI64,
          TypeKind::Bool, TypeKind::Str}},
    }};
    return table;
  }

  inline const RequiredOperationInfo* requiredOperationInfo(RequiredOperation operation) {
    const auto& table = requiredOperationTable();
    const auto index = static_cast<std::size_t>(operation);
    return index < table.size() ? &table[index] : nullptr;
  }

} // namespace noria
