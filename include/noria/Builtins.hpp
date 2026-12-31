#pragma once

#include "noria/SemanticTables.hpp"
#include "noria/Types.hpp"

#include <array>
#include <cstddef>
#include <sstream>
#include <stdexcept>
#include <string>
#include <string_view>

namespace noria {

  enum class BuiltinId {
    Print,
    PrintInt,
    PrintFloat,
    PrintChar,
    Println,
    Sqrt,
    Pow,
    Len,
    ParseInt,
    Assert,
    Invalid,
    RtAlloc,
    RtRealloc,
    RtRelease,
    RtSizeof,
    RtLoad,
    RtStore,
    RtDrop,
    RtLoadPtr,
    RtStorePtr,
    RtLoadI32,
    RtStoreI32,
    RtTrap,
    RtNull,
    RtPtrEq,
    RtHash,
    RtByteOffset,
  };

  enum class Visibility { Public, Internal };

  enum class MismatchStyle { PerArgument, AllArguments };

  struct BuiltinSignature {
    BuiltinId id;
    std::string_view name;
    Visibility visibility;
    std::size_t arity;
    std::array<TypeKind, 3> parameters;
    TypeKind returnKind;
    MismatchStyle style;
    // The caller must check or propagate the result, as for a user function that can return
    // INVALID_INPUT.
    bool canReturnInvalidInput = false;
  };

  inline constexpr std::array<BuiltinSignature, 27> builtinSignatures{{
      {BuiltinId::Print,
       "print",
       Visibility::Public,
       1,
       {TypeKind::Str, TypeKind::Void, TypeKind::Void},
       TypeKind::Void,
       MismatchStyle::PerArgument},
      {BuiltinId::PrintInt,
       "print_int",
       Visibility::Public,
       1,
       {TypeKind::I32, TypeKind::Void, TypeKind::Void},
       TypeKind::Void,
       MismatchStyle::PerArgument},
      {BuiltinId::PrintFloat,
       "print_float",
       Visibility::Public,
       1,
       {TypeKind::F64, TypeKind::Void, TypeKind::Void},
       TypeKind::Void,
       MismatchStyle::PerArgument},
      {BuiltinId::PrintChar,
       "print_char",
       Visibility::Public,
       1,
       {TypeKind::I32, TypeKind::Void, TypeKind::Void},
       TypeKind::Void,
       MismatchStyle::PerArgument},
      {BuiltinId::Println,
       "println",
       Visibility::Public,
       0,
       {TypeKind::Void, TypeKind::Void, TypeKind::Void},
       TypeKind::Void,
       MismatchStyle::PerArgument},
      {BuiltinId::Sqrt,
       "sqrt",
       Visibility::Public,
       1,
       {TypeKind::F64, TypeKind::Void, TypeKind::Void},
       TypeKind::F64,
       MismatchStyle::PerArgument},
      {BuiltinId::Pow,
       "pow",
       Visibility::Public,
       2,
       {TypeKind::F64, TypeKind::F64, TypeKind::Void},
       TypeKind::F64,
       MismatchStyle::AllArguments},
      {BuiltinId::Len,
       "len",
       Visibility::Public,
       1,
       {TypeKind::Str, TypeKind::Void, TypeKind::Void},
       TypeKind::I32,
       MismatchStyle::PerArgument},
      // INVALID_INPUT when the text is not an optional '-' followed by decimal digits, or the
      // number does not fit in an i32.
      {BuiltinId::ParseInt,
       "parse_int",
       Visibility::Public,
       1,
       {TypeKind::Str, TypeKind::Void, TypeKind::Void},
       TypeKind::I32,
       MismatchStyle::PerArgument,
       true},
      // Only valid inside a `test`; a failure is reported and the test keeps running.
      {BuiltinId::Assert,
       "assert",
       Visibility::Public,
       1,
       {TypeKind::Bool, TypeKind::Void, TypeKind::Void},
       TypeKind::Void,
       MismatchStyle::PerArgument},
      // `INVALID(local)` or `INVALID(call)`: whether a call returned INVALID_INPUT. The type
      // checker restricts the argument, so the parameter kind here is only a placeholder.
      {BuiltinId::Invalid,
       "invalid",
       Visibility::Public,
       1,
       {TypeKind::TypeParam, TypeKind::Void, TypeKind::Void},
       TypeKind::Bool,
       MismatchStyle::PerArgument},
      {BuiltinId::RtAlloc,
       "__rt_alloc",
       Visibility::Internal,
       1,
       {TypeKind::I32, TypeKind::Void, TypeKind::Void},
       TypeKind::RawPtr,
       MismatchStyle::PerArgument},
      {BuiltinId::RtRealloc,
       "__rt_realloc",
       Visibility::Internal,
       2,
       {TypeKind::RawPtr, TypeKind::I32, TypeKind::Void},
       TypeKind::RawPtr,
       MismatchStyle::PerArgument},
      {BuiltinId::RtRelease,
       "__rt_release",
       Visibility::Internal,
       1,
       {TypeKind::RawPtr, TypeKind::Void, TypeKind::Void},
       TypeKind::Void,
       MismatchStyle::PerArgument},
      {BuiltinId::RtSizeof,
       "__rt_sizeof",
       Visibility::Internal,
       0,
       {TypeKind::Void, TypeKind::Void, TypeKind::Void},
       TypeKind::I32,
       MismatchStyle::PerArgument},
      {BuiltinId::RtLoad,
       "__rt_load",
       Visibility::Internal,
       2,
       {TypeKind::RawPtr, TypeKind::I32, TypeKind::Void},
       TypeKind::TypeParam,
       MismatchStyle::PerArgument},
      {BuiltinId::RtStore,
       "__rt_store",
       Visibility::Internal,
       3,
       {TypeKind::RawPtr, TypeKind::I32, TypeKind::TypeParam},
       TypeKind::Void,
       MismatchStyle::PerArgument},
      {BuiltinId::RtDrop,
       "__rt_drop",
       Visibility::Internal,
       2,
       {TypeKind::RawPtr, TypeKind::I32, TypeKind::Void},
       TypeKind::Void,
       MismatchStyle::PerArgument},
      {BuiltinId::RtLoadPtr,
       "__rt_load_ptr",
       Visibility::Internal,
       2,
       {TypeKind::RawPtr, TypeKind::I32, TypeKind::Void},
       TypeKind::RawPtr,
       MismatchStyle::PerArgument},
      {BuiltinId::RtStorePtr,
       "__rt_store_ptr",
       Visibility::Internal,
       3,
       {TypeKind::RawPtr, TypeKind::I32, TypeKind::RawPtr},
       TypeKind::Void,
       MismatchStyle::PerArgument},
      {BuiltinId::RtLoadI32,
       "__rt_load_i32",
       Visibility::Internal,
       2,
       {TypeKind::RawPtr, TypeKind::I32, TypeKind::Void},
       TypeKind::I32,
       MismatchStyle::PerArgument},
      {BuiltinId::RtStoreI32,
       "__rt_store_i32",
       Visibility::Internal,
       3,
       {TypeKind::RawPtr, TypeKind::I32, TypeKind::I32},
       TypeKind::Void,
       MismatchStyle::PerArgument},
      {BuiltinId::RtTrap,
       "__rt_trap",
       Visibility::Internal,
       1,
       {TypeKind::Str, TypeKind::Void, TypeKind::Void},
       TypeKind::Void,
       MismatchStyle::PerArgument},
      {BuiltinId::RtNull,
       "__rt_null",
       Visibility::Internal,
       0,
       {TypeKind::Void, TypeKind::Void, TypeKind::Void},
       TypeKind::RawPtr,
       MismatchStyle::PerArgument},
      {BuiltinId::RtPtrEq,
       "__rt_ptr_eq",
       Visibility::Internal,
       2,
       {TypeKind::RawPtr, TypeKind::RawPtr, TypeKind::Void},
       TypeKind::Bool,
       MismatchStyle::PerArgument},
      {BuiltinId::RtHash,
       "__rt_hash",
       Visibility::Internal,
       1,
       {TypeKind::TypeParam, TypeKind::Void, TypeKind::Void},
       TypeKind::I32,
       MismatchStyle::PerArgument},
      {BuiltinId::RtByteOffset,
       "__rt_byte_offset",
       Visibility::Internal,
       2,
       {TypeKind::RawPtr, TypeKind::I32, TypeKind::Void},
       TypeKind::RawPtr,
       MismatchStyle::PerArgument},
  }};

  inline const BuiltinSignature* lookupBuiltin(std::string_view name) {
    for (const BuiltinSignature& signature : builtinSignatures) {
      if (signature.name == name)
        return &signature;
    }
    return nullptr;
  }

  inline bool builtinArityMatches(const BuiltinSignature& signature, std::size_t argumentCount) {
    return argumentCount == signature.arity;
  }

  inline Type builtinTypeFromKind(TypeKind kind) {
    switch (kind) {
    case TypeKind::I32: return Type::i32();
    case TypeKind::F64: return Type::f64();
    case TypeKind::Bool: return Type::boolean();
    case TypeKind::Str: return Type::str();
    case TypeKind::RawPtr: return Type::rawPtr();
    case TypeKind::Void: return Type::voidType();
    case TypeKind::Array:
    case TypeKind::Struct:
    case TypeKind::TypeParam:
    case TypeKind::ImplTag: throw std::logic_error("builtin kind requires a payload");
    }
    throw std::logic_error("unknown builtin type kind");
  }

  inline std::string formatBuiltinArityError(const BuiltinSignature& signature) {
    std::ostringstream out;
    out << signature.name << " expects " << signature.arity;
    if (signature.arity == 1)
      out << " argument";
    else
      out << " arguments";
    return out.str();
  }

  inline std::string formatBuiltinPerArgumentMismatch(std::string_view name, TypeKind expected,
                                                      std::string_view actualName) {
    const TypeKindInfo* info = typeKindInfo(expected);
    const std::string_view expectedName = info == nullptr ? "<unknown>" : info->displayName;
    return std::string(name) + " expects " + std::string(expectedName) + ", got " +
           std::string(actualName);
  }

  inline std::string formatBuiltinAllArgumentsMismatch(std::string_view name, TypeKind expected,
                                                       std::string_view firstName,
                                                       std::string_view secondName) {
    const TypeKindInfo* info = typeKindInfo(expected);
    const std::string_view expectedName = info == nullptr ? "<unknown>" : info->displayName;
    return std::string(name) + " expects " + std::string(expectedName) + " arguments, got " +
           std::string(firstName) + " and " + std::string(secondName);
  }

} // namespace noria
