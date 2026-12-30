#pragma once

#include "noria/Ast.hpp"
#include "noria/Constraints.hpp"
#include "noria/HashTable.hpp"
#include "noria/Types.hpp"

#include <array>
#include <cstddef>
#include <optional>
#include <string_view>
#include <type_traits>
#include <unordered_map>
#include <vector>

namespace noria {

  namespace {
    constexpr std::size_t NUM_BINARY_OPS = 18;
    constexpr std::size_t NUM_UNARY_OPS = 3;
    constexpr std::size_t NUM_TYPE_KINDS = 10;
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

  enum class BinaryTypeCheckRule {
    Logical,
    Numeric,
    Integer,
    OrderedComparison,
    Equality,
    Count, // Not a rule: keep last. Sizes the check dispatch table in TypeCheckerExpressions.cpp.
  };

  enum class IntegerSafetyRule {
    None,
    SignedDivisionOrRemainder,
    ShiftCount,
  };

  enum class UnaryTypeCheckRule {
    Numeric,
    Boolean,
    Integer,
    Count, // Not a rule: keep last. Sizes the check dispatch table in TypeCheckerExpressions.cpp.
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
    std::string_view LLVMIntegerInstruction;
    std::string_view LLVMFloatInstruction;
    std::string_view LLVMIntegerPredicate;
    std::string_view LLVMFloatPredicate;
    IntegerSafetyRule integerSafetyRule = IntegerSafetyRule::None;
  };

  struct UnaryOperatorInfo {
    std::string_view symbol;
    UnaryTypeCheckRule typeCheckRule;
    UnaryCodegenRule codegenRule;
  };

  struct TypeKindInfo {
    std::string_view displayName;
    std::string_view LLVMName;
    std::string_view mangleAtom;
    std::optional<std::size_t> runtimeElementSize;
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

  inline std::string_view containerOperationHiddenName(StandardContainer container,
                                                       ContainerOperation operation) {
    switch (container) {
    case StandardContainer::Sequence:
      switch (operation) {
      case ContainerOperation::New: return "__noria_sequence_new";
      case ContainerOperation::Get: return "__noria_sequence_get";
      case ContainerOperation::Set: return "__noria_sequence_set";
      case ContainerOperation::Drop: return "__noria_sequence_drop";
      case ContainerOperation::Clone: return "__noria_sequence_clone";
      default: return "";
      }
    case StandardContainer::Dictionary:
      switch (operation) {
      case ContainerOperation::New: return "__noria_dictionary_new";
      case ContainerOperation::Get: return "__noria_dictionary_get";
      case ContainerOperation::Contains: return "__noria_dictionary_contains";
      case ContainerOperation::Insert: return "__noria_dictionary_insert";
      case ContainerOperation::Drop: return "__noria_dictionary_drop";
      case ContainerOperation::Clone: return "__noria_dictionary_clone";
      default: return "";
      }
    case StandardContainer::Set:
      switch (operation) {
      case ContainerOperation::New: return "__noria_set_new";
      case ContainerOperation::Contains: return "__noria_set_contains";
      case ContainerOperation::Drop: return "__noria_set_drop";
      case ContainerOperation::Clone: return "__noria_set_clone";
      default: return "";
      }
    }
    return "";
  }

  // Indexed by the enumerator's value: entries must stay in declaration order.
  inline const std::array<BinaryOperatorInfo, NUM_BINARY_OPS>& binaryOperatorTable() {
    static const std::array<BinaryOperatorInfo, NUM_BINARY_OPS> table = {{
        {"+", BinaryTypeCheckRule::Numeric, false, false, "add", "fadd", "", ""},
        {"-", BinaryTypeCheckRule::Numeric, false, false, "sub", "fsub", "", ""},
        {"*", BinaryTypeCheckRule::Numeric, false, false, "mul", "fmul", "", ""},
        {"/", BinaryTypeCheckRule::Numeric, false, false, "sdiv", "fdiv", "", "",
         IntegerSafetyRule::SignedDivisionOrRemainder},
        {"%", BinaryTypeCheckRule::Integer, false, false, "srem", "", "", "",
         IntegerSafetyRule::SignedDivisionOrRemainder},
        {"&&", BinaryTypeCheckRule::Logical, true, false, "", "", "", ""},
        {"||", BinaryTypeCheckRule::Logical, true, false, "", "", "", ""},
        {"&", BinaryTypeCheckRule::Integer, false, false, "and", "", "", ""},
        {"|", BinaryTypeCheckRule::Integer, false, false, "or", "", "", ""},
        {"^", BinaryTypeCheckRule::Integer, false, false, "xor", "", "", ""},
        {"<<", BinaryTypeCheckRule::Integer, false, false, "shl", "", "", "",
         IntegerSafetyRule::ShiftCount},
        {">>", BinaryTypeCheckRule::Integer, false, false, "ashr", "", "", "",
         IntegerSafetyRule::ShiftCount},
        {"<", BinaryTypeCheckRule::OrderedComparison, false, true, "", "", "slt", "olt"},
        {"<=", BinaryTypeCheckRule::OrderedComparison, false, true, "", "", "sle", "ole"},
        {">", BinaryTypeCheckRule::OrderedComparison, false, true, "", "", "sgt", "ogt"},
        {">=", BinaryTypeCheckRule::OrderedComparison, false, true, "", "", "sge", "oge"},
        {"==", BinaryTypeCheckRule::Equality, false, true, "", "", "eq", "oeq"},
        {"!=", BinaryTypeCheckRule::Equality, false, true, "", "", "ne", "une"},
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
        {"i32", "i32", "s.i32", 4},
        {"f64", "double", "s.f64", 8},
        {"bool", "i1", "s.bool", 1},
        {"str", "ptr", "s.str", 8},
        {"", "ptr", "", 8},
        {"", "", "", std::nullopt},
        {"", "", "", std::nullopt},
        {"", "", "", std::nullopt},
        {"__rt_ptr", "ptr", "s.rt_ptr", 8},
        {"void", "void", "s.void", std::nullopt},
    }};
    return table;
  }

  inline const TypeKindInfo* typeKindInfo(TypeKind kind) {
    const auto& table = typeKindTable();
    const auto index = static_cast<std::size_t>(kind);
    return index < table.size() ? &table[index] : nullptr;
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
    const std::size_t dollarIndex = name.find('$');
    const std::string_view base =
        dollarIndex == std::string_view::npos ? name : name.substr(0, dollarIndex);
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
        {"<", {TypeKind::I32, TypeKind::F64}},
        {"==", {TypeKind::I32, TypeKind::F64, TypeKind::Bool, TypeKind::Str}},
        {"hash", {TypeKind::I32, TypeKind::Bool, TypeKind::Str}},
    }};
    return table;
  }

  inline const RequiredOperationInfo* requiredOperationInfo(RequiredOperation operation) {
    const auto& table = requiredOperationTable();
    const auto index = static_cast<std::size_t>(operation);
    return index < table.size() ? &table[index] : nullptr;
  }

} // namespace noria
