#include "noria/Parser.hpp"

#include "noria/Diagnostic.hpp"
#include "noria/SemanticTables.hpp"

#include <optional>
#include <span>
#include <stddef.h>
#include <stdint.h>
#include <string>
#include <string_view>
#include <unordered_set>
#include <utility>
#include <vector>

namespace noria {

  namespace {

    // The lexer gives every function keyword TokenKind::Fn and lowercases its text, so the spelling
    // is the only record of which one was written.
    ast::FunctionKeyword functionKeywordFromSpelling(std::string_view spelling) {
      if (spelling == "util") {
        return ast::FunctionKeyword::Util;
      }
      if (spelling == "helper") {
        return ast::FunctionKeyword::Helper;
      }
      if (spelling == "recfn") {
        return ast::FunctionKeyword::Recfn;
      }
      return ast::FunctionKeyword::Fn;
    }

    // Counts the lines that hold at least one of the tokens. The lexer emits no token for a blank
    // or comment-only line, so those are left out.
    uint32_t countCodeLines(std::span<const Token> declarationTokens) {
      uint32_t codeLines = 0;
      uint32_t previousLine = 0; // Lines start at 1, so this matches no token.
      for (const Token& token : declarationTokens) {
        if (token.location.line != previousLine) {
          ++codeLines;
          previousLine = token.location.line;
        }
      }
      return codeLines;
    }

    // Lists the valid tags from the tag table, so the message cannot go out of date.
    std::string unknownImplementationTagMessage(std::string_view spelling) {
      std::string message = "unknown implementation tag '" + std::string(spelling) + "'; expected ";
      const auto& tags = implementationTagTable();
      for (size_t tagIndex = 0; tagIndex < tags.size(); ++tagIndex) {
        if (tagIndex != 0) {
          message += tagIndex + 1 == tags.size() ? " or " : ", ";
        }
        message += "'" + std::string(tags[tagIndex].name) + "'";
      }
      return message;
    }

  } // namespace

  ast::ImportDecl Parser::parseImportDecl() {
    const Token& importToken = expect(TokenKind::Import, "expected import declaration");
    ast::ImportDecl decl;
    decl.location = importToken.location;

    const Token& firstSegment =
        expect(TokenKind::Identifier, "expected module path after 'import'");
    decl.path.push_back(firstSegment.text);

    while (peek().kind == TokenKind::ColonColon && peek(1).kind == TokenKind::Identifier) {
      expect(TokenKind::ColonColon, "expected module path segment after '::'");
      decl.path.push_back(
          expect(TokenKind::Identifier, "expected module path segment after '::'").text);
    }

    if (decl.path.size() < 2) {
      throw CompileError(formatDiagnostic(importToken.location, "incomplete module path '" +
                                                                    decl.path.front() +
                                                                    "'; expected 'std::<module>'"));
    }

    // Shown as written, because a name meant for the import list (`std::mathx::square;`) is
    // taken as one more path segment, and the message must show that.
    std::string modulePath = decl.path.front();
    for (size_t segment = 1; segment < decl.path.size(); ++segment) {
      modulePath += "::";
      modulePath += decl.path[segment];
    }
    expect(TokenKind::ColonColon, "expected '::{' after module path '" + modulePath + "'");
    expect(TokenKind::LeftBrace, "expected '{' after '" + modulePath + "::'");

    do {
      const Token& name = expect(TokenKind::Identifier, "expected imported name");
      decl.names.push_back(ast::ImportedName{name.text, name.location});
    } while (match(TokenKind::Comma));

    expect(TokenKind::RightBrace, "expected ',' or '}' after imported name");
    expect(TokenKind::Semicolon, "expected ';' after import declaration");

    return decl;
  }

  ast::StructDecl Parser::parseStructDecl() {
    const Token& structToken = expect(TokenKind::Struct, "expected struct declaration");
    const Token& name = expect(TokenKind::Identifier, "expected struct name");

    ast::StructDecl decl;
    decl.name = name.text;
    decl.location = structToken.location;

    if (peek().kind == TokenKind::Less) {
      decl.typeParams = parseTypeParameterList();
    }

    const std::unordered_set<std::string> savedTypeParams = std::move(typeParamsInScope_);
    typeParamsInScope_.clear();
    for (const auto& typeParam : decl.typeParams) {
      typeParamsInScope_.insert(typeParam.name);
    }

    expect(TokenKind::LeftBrace, "expected '{' after struct name");

    ast::FieldVisibility currentVisibility = ast::FieldVisibility::Public;
    while (!match(TokenKind::RightBrace)) {
      if (peek().kind == TokenKind::End) {
        throw CompileError(formatDiagnostic(peek().location, "unterminated struct body"));
      }

      if (match(TokenKind::Private)) {
        expect(TokenKind::Colon, "expected ':' after 'private'");
        currentVisibility = ast::FieldVisibility::Private;
        continue;
      }

      if (match(TokenKind::Public)) {
        expect(TokenKind::Colon, "expected ':' after 'public'");
        currentVisibility = ast::FieldVisibility::Public;
        continue;
      }

      TypedBinding field = parseTypedBinding("expected field name", "expected field type");
      if (peek().kind == TokenKind::Comma) [[unlikely]] {
        throw CompileError(
            formatDiagnostic(peek().location, "struct fields end with ';', not ','"));
      }
      expect(TokenKind::Semicolon, "expected ';' after field declaration");
      decl.fields.push_back(
          ast::StructField{field.name, std::move(field.type), field.location, currentVisibility});
    }

    typeParamsInScope_ = std::move(savedTypeParams);

    return decl;
  }

  std::vector<ast::TypeParameter> Parser::parseTypeParameterList() {
    expect(TokenKind::Less, "expected '<' before type parameters");
    if (peek().kind == TokenKind::Greater) {
      throw CompileError(formatDiagnostic(
          peek().location, "generic declaration requires at least one type parameter"));
    }

    std::vector<ast::TypeParameter> typeParams;
    std::unordered_set<std::string> seenTypeParams;
    while (true) {
      const Token& typeParam = expect(TokenKind::Identifier, "expected type parameter name");
      if (!seenTypeParams.insert(typeParam.text).second) {
        throw CompileError(formatDiagnostic(typeParam.location,
                                            "duplicate type parameter '" + typeParam.text + "'"));
      }
      if (implementationTagFromName(typeParam.text)) {
        throw CompileError(
            formatDiagnostic(typeParam.location, "implementation tag '" + typeParam.text +
                                                     "' cannot be a type parameter"));
      }
      typeParams.push_back(ast::TypeParameter{typeParam.text, typeParam.location});

      if (!match(TokenKind::Comma)) {
        break;
      }
    }

    expect(TokenKind::Greater, "expected ',' or '>' after type parameter");
    return typeParams;
  }

  ast::Function Parser::parseFunction() {
    const size_t firstTokenIndex = index_;
    const Token& fnToken = expect(TokenKind::Fn, "expected function declaration");
    const Token& name = expect(TokenKind::Identifier, "expected function name");

    ast::Function function;
    function.name = name.text;
    function.location = fnToken.location;
    function.keyword = functionKeywordFromSpelling(fnToken.text);

    if (peek().kind == TokenKind::Less) {
      function.typeParams = parseTypeParameterList();
    }

    const std::unordered_set<std::string> savedTypeParams = std::move(typeParamsInScope_);
    typeParamsInScope_.clear();
    for (const auto& typeParam : function.typeParams) {
      typeParamsInScope_.insert(typeParam.name);
    }

    expect(TokenKind::LeftParen, "expected '(' after function name");
    auto parameters = parseFunctionParameters();
    expect(TokenKind::RightParen, "expected ',' or ')' after function parameter");

    function.parameters = std::move(parameters);
    if (match(TokenKind::Arrow)) {
      function.returnType = parseTypeAnnotation("expected return type");
    }

    if (peek().kind == TokenKind::Impl) {
      if (function.typeParams.empty()) {
        throw CompileError(
            formatDiagnostic(peek().location, "impl clause requires a generic function"));
      }

      expect(TokenKind::Impl, "expected 'impl' clause");
      const Token& tagToken = expect(TokenKind::Identifier, "expected implementation tag name");
      const std::optional<ImplementationTag> tag = implementationTagFromName(tagToken.text);
      if (!tag) {
        throw CompileError(
            formatDiagnostic(tagToken.location, unknownImplementationTagMessage(tagToken.text)));
      }
      function.implTag = *tag;
    }

    function.body = parseBlock();
    function.codeLineCount =
        countCodeLines(tokens_.subspan(firstTokenIndex, index_ - firstTokenIndex));

    typeParamsInScope_ = std::move(savedTypeParams);

    return function;
  }

  std::vector<ast::Parameter> Parser::parseFunctionParameters() {
    std::vector<ast::Parameter> parameters;

    if (peek().kind == TokenKind::RightParen) {
      return parameters;
    }

    while (true) {
      TypedBinding parameter =
          parseTypedBinding("expected parameter name", "expected parameter type");
      parameters.push_back(
          ast::Parameter{parameter.name, std::move(parameter.type), parameter.location});

      if (!match(TokenKind::Comma)) {
        // parameters tokens are either identifiers colons typenames or commas, comma is the only
        // case left here so we can break the loop
        break;
      }
    }

    return parameters;
  }

} // namespace noria
