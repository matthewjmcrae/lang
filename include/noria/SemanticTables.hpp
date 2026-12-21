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

  template <typename Enum>
  inline constexpr std::size_t enumCount = static_cast<std::size_t>(Enum::Count);
  inline constexpr std::size_t typeKindCount = static_cast<std::size_t>(TypeKind::Void) + 1;

  // True when row i of an enum-indexed table describes the enumerator with value i. The tables
  // below are looked up by enumerator value, so a reordered enum or a missing row would
  // otherwise silently hand out another entry's metadata.
  template <typename Table, typename Row, typename Enum>
  constexpr bool rowsMatchEnum(const Table& table, Enum Row::*field) {
    for (std::size_t index = 0; index < table.size(); ++index) {
      if (static_cast<std::size_t>(table[index].*field) != index) {
        return false;
      }
    }
    return true;
  }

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
  };

  enum class UnaryCodegenRule {
    Negate,
    LogicalNot,
    BitNot,
  };

  struct BinaryOperatorInfo {
    ast::BinaryOperator op;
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
    ast::UnaryOperator op;
    std::string_view symbol;
    UnaryTypeCheckRule typeCheckRule;
    UnaryCodegenRule codegenRule;
  };

  struct TypeKindInfo {
    TypeKind kind;
    std::string_view displayName;
    std::string_view LLVMName;
    std::string_view mangleAtom;
    std::optional<std::size_t> runtimeElementSize;
  };

  struct ImplementationTagInfo {
    ImplementationTag tag;
    std::string_view name;
    std::vector<RequiredOperation> requiredOperations;
  };

  struct RequiredOperationInfo {
    RequiredOperation operation;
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

  // Indexed by the enumerator's value; rowsMatchEnum below checks rows are in enum order.
  inline const std::array<BinaryOperatorInfo, enumCount<ast::BinaryOperator>>&
  binaryOperatorTable() {
    using Op = ast::BinaryOperator;
    static constexpr auto table = std::to_array<BinaryOperatorInfo>({
        {Op::Add, "+", BinaryTypeCheckRule::Numeric, false, false, "add", "fadd", "", ""},
        {Op::Subtract, "-", BinaryTypeCheckRule::Numeric, false, false, "sub", "fsub", "", ""},
        {Op::Multiply, "*", BinaryTypeCheckRule::Numeric, false, false, "mul", "fmul", "", ""},
        {Op::Divide, "/", BinaryTypeCheckRule::Numeric, false, false, "sdiv", "fdiv", "", "",
         IntegerSafetyRule::SignedDivisionOrRemainder},
        {Op::Modulo, "%", BinaryTypeCheckRule::Integer, false, false, "srem", "", "", "",
         IntegerSafetyRule::SignedDivisionOrRemainder},
        {Op::And, "&&", BinaryTypeCheckRule::Logical, true, false, "", "", "", ""},
        {Op::Or, "||", BinaryTypeCheckRule::Logical, true, false, "", "", "", ""},
        {Op::BitAnd, "&", BinaryTypeCheckRule::Integer, false, false, "and", "", "", ""},
        {Op::BitOr, "|", BinaryTypeCheckRule::Integer, false, false, "or", "", "", ""},
        {Op::BitXor, "^", BinaryTypeCheckRule::Integer, false, false, "xor", "", "", ""},
        {Op::Shl, "<<", BinaryTypeCheckRule::Integer, false, false, "shl", "", "", "",
         IntegerSafetyRule::ShiftCount},
        {Op::Shr, ">>", BinaryTypeCheckRule::Integer, false, false, "ashr", "", "", "",
         IntegerSafetyRule::ShiftCount},
        {Op::Less, "<", BinaryTypeCheckRule::OrderedComparison, false, true, "", "", "slt", "olt"},
        {Op::LessEqual, "<=", BinaryTypeCheckRule::OrderedComparison,
         false, true, "", "", "sle", "ole"},
        {Op::Greater, ">", BinaryTypeCheckRule::OrderedComparison,
         false, true, "", "", "sgt", "ogt"},
        {Op::GreaterEqual, ">=", BinaryTypeCheckRule::OrderedComparison,
         false, true, "", "", "sge", "oge"},
        {Op::Equal, "==", BinaryTypeCheckRule::Equality, false, true, "", "", "eq", "oeq"},
        {Op::NotEqual, "!=", BinaryTypeCheckRule::Equality, false, true, "", "", "ne", "une"},
    });
    static_assert(table.size() == enumCount<Op>);
    static_assert(rowsMatchEnum(table, &BinaryOperatorInfo::op));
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

  inline const std::array<UnaryOperatorInfo, enumCount<ast::UnaryOperator>>&
  unaryOperatorTable() {
    static constexpr auto table = std::to_array<UnaryOperatorInfo>({
        {ast::UnaryOperator::Negate, "-", UnaryTypeCheckRule::Numeric, UnaryCodegenRule::Negate},
        {ast::UnaryOperator::Not, "!", UnaryTypeCheckRule::Boolean, UnaryCodegenRule::LogicalNot},
        {ast::UnaryOperator::BitNot, "~", UnaryTypeCheckRule::Integer, UnaryCodegenRule::BitNot},
    });
    static_assert(table.size() == enumCount<ast::UnaryOperator>);
    static_assert(rowsMatchEnum(table, &UnaryOperatorInfo::op));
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

  inline const std::array<TypeKindInfo, typeKindCount>& typeKindTable() {
    static constexpr auto table = std::to_array<TypeKindInfo>({
        {TypeKind::I32, "i32", "i32", "s.i32", 4},
        {TypeKind::F64, "f64", "double", "s.f64", 8},
        {TypeKind::Bool, "bool", "i1", "s.bool", 1},
        {TypeKind::Str, "str", "ptr", "s.str", 8},
        {TypeKind::Array, "", "ptr", "", 8},
        {TypeKind::Struct, "", "", "", std::nullopt},
        {TypeKind::TypeParam, "", "", "", std::nullopt},
        {TypeKind::ImplTag, "", "", "", std::nullopt},
        {TypeKind::RawPtr, "__rt_ptr", "ptr", "s.rt_ptr", 8},
        {TypeKind::Void, "void", "void", "s.void", std::nullopt},
    });
    static_assert(table.size() == typeKindCount);
    static_assert(rowsMatchEnum(table, &TypeKindInfo::kind));
    return table;
  }

  inline const TypeKindInfo* typeKindInfo(TypeKind kind) {
    const auto& table = typeKindTable();
    const auto index = static_cast<std::size_t>(kind);
    return index < table.size() ? &table[index] : nullptr;
  }

  inline const std::array<ImplementationTagInfo, enumCount<ImplementationTag>>&
  implementationTagTable() {
    // Not constexpr: rows own a std::vector. Row order is checked by semantic_tables_test.
    static const auto table = std::to_array<ImplementationTagInfo>({
        {ImplementationTag::Arr, "arr", {}},
        {ImplementationTag::List, "list", {}},
        {ImplementationTag::Bst,
         "bst",
         {RequiredOperation::LessThan, RequiredOperation::Equality}},
        {ImplementationTag::Hashmap,
         "hashmap",
         {RequiredOperation::Equality, RequiredOperation::Hash}},
    });
    static_assert(table.size() == enumCount<ImplementationTag>);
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

  inline const std::array<RequiredOperationInfo, enumCount<RequiredOperation>>&
  requiredOperationTable() {
    // Not constexpr: rows own a std::vector. Row order is checked by semantic_tables_test.
    static const auto table = std::to_array<RequiredOperationInfo>({
        {RequiredOperation::LessThan, "<", {TypeKind::I32, TypeKind::F64}},
        {RequiredOperation::Equality,
         "==",
         {TypeKind::I32, TypeKind::F64, TypeKind::Bool, TypeKind::Str}},
        {RequiredOperation::Hash, "hash", {TypeKind::I32, TypeKind::Bool, TypeKind::Str}},
    });
    static_assert(table.size() == enumCount<RequiredOperation>);
    return table;
  }

  inline const RequiredOperationInfo* requiredOperationInfo(RequiredOperation operation) {
    const auto& table = requiredOperationTable();
    const auto index = static_cast<std::size_t>(operation);
    return index < table.size() ? &table[index] : nullptr;
  }

} // namespace noria
