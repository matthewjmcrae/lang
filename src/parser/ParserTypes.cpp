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
          {"i32", Type::i32}, {"f64", Type::f64},       {"bool", Type::boolean},
          {"str", Type::str}, {"void", Type::voidType}, {"__rt_ptr", Type::rawPtr},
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

    expectTypeArgumentsClose();
    return typeArgs;
  }

  // The lexer reads '>>' as a shift and '>=' as a comparison, but in Box<Box<i32>> or
  // `let b: Box<i32>= ...` the first '>' closes the type arguments. Consume only that '>' and
  // make the rest of the token the current one, one column later, as C++11, Java and Rust do.
  //
  // The rest goes in splitRemainder_, not into tokens_. A speculative parse that splits '>>' and
  // then rewinds must see the original shift again, and rewind() restores splitRemainder_ too.
  void Parser::expectTypeArgumentsClose() {
    const Token& current = peek();
    if (current.kind != TokenKind::Shr && current.kind != TokenKind::GreaterEqual) {
      expect(TokenKind::Greater, "expected '>' after type arguments");
      return;
    }

    // current is a token from tokens_: a remainder is '>' or '=', so it is never split again.
    const TokenKind remainderKind =
        current.kind == TokenKind::Shr ? TokenKind::Greater : TokenKind::Equal;
    SourceLocation remainderLocation = current.location;
    ++remainderLocation.column;
    splitRemainder_ = &splitRemainderStorage_.emplace_back(
        Token{remainderKind, current.text.substr(1), std::move(remainderLocation)});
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
