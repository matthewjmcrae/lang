#include "noria/Parser.hpp"

#include "noria/Diagnostic.hpp"

#include <array>
#include <optional>
#include <stddef.h>
#include <stdint.h>
#include <string>
#include <string_view>
#include <utility>
#include <vector>

namespace noria {

  namespace {

    // A fixed-size map from names to values, built at compile time in a std::array, so it
    // needs no heap allocation. Every name gets its own slot (isCollisionFree is checked by a
    // static_assert), so a lookup is one hash, one load and one string comparison, however
    // many names there are.
    template <typename Value, size_t SlotCount>
    class StaticNameMap {
      static_assert(SlotCount > 0 && (SlotCount & (SlotCount - 1)) == 0,
                    "SlotCount must be a power of two");

    public:
      struct Entry {
        std::string_view name;
        Value value{};
      };

      template <size_t EntryCount>
      constexpr explicit StaticNameMap(const std::array<Entry, EntryCount>& entries) {
        for (const Entry& entry : entries) {
          if (entry.name.empty()) {
            collisionFree_ = false;
            continue;
          }
          Entry& slot = slots_[slotIndex(entry.name)];
          if (!slot.name.empty()) {
            collisionFree_ = false;
          }
          slot = entry;
        }
      }

      constexpr bool isCollisionFree() const { return collisionFree_; }

      // Returns the value stored for name, or nullptr if name is not in the map.
      constexpr const Value* find(std::string_view name) const {
        if (name.empty()) [[unlikely]] {
          return nullptr;
        }
        const Entry& slot = slots_[slotIndex(name)];
        return slot.name == name ? &slot.value : nullptr;
      }

    private:
      // Requires a non-empty name. Empty slots keep an empty name, so they never match.
      static constexpr size_t slotIndex(std::string_view name) {
        return (static_cast<uint8_t>(name.front()) ^ name.size()) & (SlotCount - 1);
      }

      std::array<Entry, SlotCount> slots_{};
      bool collisionFree_ = true;
    };

    // A function pointer, because Type is not a literal type and so cannot be stored in a
    // constexpr table. The factories are defined in Types.cpp, so a direct call from here
    // would not be inlined either.
    using TypeFactory = Type (*)();
    using BuiltinTypeMap = StaticNameMap<TypeFactory, 16>;

    constexpr BuiltinTypeMap builtinTypes(std::to_array<BuiltinTypeMap::Entry>({
        {"i32", Type::i32},
        {"f64", Type::f64},
        {"bool", Type::boolean},
        {"str", Type::str},
        {"void", Type::voidType},
        {"__rt_ptr", Type::rawPtr},
    }));
    static_assert(builtinTypes.isCollisionFree(),
                  "two builtin type names share a slot: grow the table or change slotIndex");

  } // namespace

  std::vector<Type> Parser::parseTypeArguments() {
    expect(TokenKind::Less, "expected '<' before type arguments");
    if (peek().kind == TokenKind::Greater) {
      throw CompileError(formatDiagnostic(peek().location,
                                          "type application requires at least one type argument"));
    }

    std::vector<Type> typeArgs;
    while (true) {
      typeArgs.push_back(parseTypeArgument("expected type argument"));
      if (!match(TokenKind::Comma)) {
        break;
      }
    }

    expect(TokenKind::Greater, "expected '>' after type arguments");
    return typeArgs;
  }

  bool Parser::isClearSimpleTypeName(std::string_view name) const {
    return builtinTypes.find(name) != nullptr ||
           typeParamsInScope_.contains(std::string(name)) ||
           structNames_.contains(std::string(name));
  }

  Type Parser::parseTypeArgument(std::string_view message) {
    if (peek().kind == TokenKind::Identifier) {
      if (const std::optional<ImplementationTag> tag = implementationTagFromName(peek().text)) {
        advance();
        return Type::implementationTag(*tag);
      }
    }

    return parseTypeAnnotation(message);
  }

  Type Parser::parseTypeAnnotation(std::string_view message) {
    if (peek().kind == TokenKind::LeftBracket) {
      advance();
      Type elementType = parseTypeAnnotation("expected array element type");
      expect(TokenKind::RightBracket, "expected ']' after array element type");
      return Type::array(std::move(elementType));
    }

    const Token& token = expect(TokenKind::Identifier, message);

    if (typeParamsInScope_.contains(token.text)) {
      return Type::typeParam(token.text);
    }

    if (const TypeFactory* makeBuiltinType = builtinTypes.find(token.text)) {
      return (*makeBuiltinType)();
    }

    if (const std::optional<ImplementationTag> tag = implementationTagFromName(token.text)) {
      return Type::implementationTag(*tag);
    }

    if (peek().kind == TokenKind::Less) {
      std::vector<Type> typeArgs = parseTypeArguments();
      return Type::structType(token.text, std::move(typeArgs));
    }

    return Type::structType(token.text);
  }

} // namespace noria
