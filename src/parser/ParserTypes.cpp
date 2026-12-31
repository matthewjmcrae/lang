#include "noria/Parser.hpp"

#include "noria/Diagnostic.hpp"

#include <optional>
#include <string>
#include <string_view>
#include <unordered_map>
#include <utility>
#include <vector>

namespace noria {

  namespace {

    std::optional<Type> builtinTypeFromName(std::string_view name) {
      using TypeFactory = Type (*)();
      static const std::unordered_map<std::string_view, TypeFactory> builtinTypes = {
          {"i32", Type::i32},   {"ui8", Type::ui8},   {"ui16", Type::ui16},
          {"ui32", Type::ui32}, {"ui64", Type::ui64}, {"f64", Type::f64},
          {"bool", Type::boolean}, {"str", Type::str}, {"void", Type::voidType},
          {"__rt_ptr", Type::rawPtr},
      };

      if (const auto type = builtinTypes.find(name); type != builtinTypes.end()) {
        return type->second();
      }
      return std::nullopt;
    }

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
    return builtinTypeFromName(name).has_value() ||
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

    if (std::optional<Type> builtinType = builtinTypeFromName(token.text)) {
      return *builtinType;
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
