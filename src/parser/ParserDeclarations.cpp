#include "noria/Parser.hpp"

#include "noria/Diagnostic.hpp"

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
      throw CompileError(
          formatDiagnostic(importToken.location, "expected module path after 'import'"));
    }

    expect(TokenKind::ColonColon, "expected '::' after module path");
    expect(TokenKind::LeftBrace, "expected '{' after module path");

    do {
      const Token& name = expect(TokenKind::Identifier, "expected imported name");
      decl.names.push_back(ast::ImportedName{name.text, name.location});
    } while (match(TokenKind::Comma));

    expect(TokenKind::RightBrace, "expected '}' after imported names");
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

    expect(TokenKind::Greater, "expected '>' after type parameters");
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
    expect(TokenKind::RightParen, "expected ')' after function parameters");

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
        throw CompileError(formatDiagnostic(tagToken.location,
                                            "unknown implementation tag '" + tagToken.text + "'"));
      }
      function.implTag = *tag;
    }

    bodyCanReturnInvalidInput_ = false;
    function.body = parseBlock();
    function.canReturnInvalidInput = bodyCanReturnInvalidInput_;
    function.codeLineCount =
        countCodeLines(tokens_.subspan(firstTokenIndex, index_ - firstTokenIndex));

    typeParamsInScope_ = std::move(savedTypeParams);

    return function;
  }

  // A function declared with a marker. Either marker promises the function never returns
  // INVALID_INPUT:
  //   `[[allvalid]]`     every input is valid.
  //   `[[assumevalid]]`  the function does not check its inputs. Exactly one `/ASSUMES: <text>`
  //                      line, on the line above the marker, states what they must be. The
  //                      compiler requires the line but does not read its text.
  // Double brackets set a marker apart from an array type or literal, which use single ones.
  // The marker words are only words here, so they stay usable as ordinary names elsewhere.
  ast::Function Parser::parseMarkedFunction() {
    const Token* assumes = nullptr;
    if (peek().kind == TokenKind::Assumes) {
      assumes = &advance();
      if (peek().kind == TokenKind::Assumes) {
        throw CompileError(formatDiagnostic(peek().location,
                                            "a function states its assumptions in one '/ASSUMES:' "
                                            "line; expected '[[assumevalid]]' after it"));
      }
    }
    // Every other place a `/ASSUMES:` line can sit at the top level gets this one message.
    const auto failMisplacedAssumes = [&]() {
      throw CompileError(formatDiagnostic(
          assumes->location,
          "a '/ASSUMES:' line must sit on the line above an '[[assumevalid]]' function"));
    };
    if (assumes != nullptr && peek().kind != TokenKind::LeftBracket) {
      failMisplacedAssumes();
    }

    const SourceLocation declarationStart =
        expect(TokenKind::LeftBracket, "expected '[[' before function marker").location;
    if (peek().kind != TokenKind::LeftBracket) {
      const std::string_view intended = peek().text == "assumevalid" ? "assumevalid" : "allvalid";
      throw CompileError(
          formatDiagnostic(peek().location, "function markers use double brackets; write '[[" +
                                                std::string(intended) + "]]'"));
    }
    advance();
    const Token& word = expect(TokenKind::Identifier,
                               "expected function marker '[[allvalid]]' or '[[assumevalid]]'");
    ast::FunctionMarker marker = ast::FunctionMarker::None;
    if (word.text == "allvalid") {
      marker = ast::FunctionMarker::AllValid;
    } else if (word.text == "assumevalid") {
      marker = ast::FunctionMarker::AssumeValid;
    } else {
      throw CompileError(
          formatDiagnostic(word.location, "unknown function marker '" + word.text +
                                              "'; expected '[[allvalid]]' or '[[assumevalid]]'"));
    }
    const std::string closeMessage = "expected ']]' after '" + word.text + "'";
    expect(TokenKind::RightBracket, closeMessage);
    expect(TokenKind::RightBracket, closeMessage);

    if (marker == ast::FunctionMarker::AssumeValid) {
      if (assumes == nullptr) {
        throw CompileError(formatDiagnostic(declarationStart,
                                            "'[[assumevalid]]' must follow a '/ASSUMES:' line "
                                            "stating what the function assumes about its inputs"));
      }
      if (declarationStart.line != assumes->location.line + 1) {
        throw CompileError(formatDiagnostic(
            declarationStart, "'[[assumevalid]]' must be on the line after '/ASSUMES:'"));
      }
    } else if (assumes != nullptr) {
      failMisplacedAssumes();
    }

    if (peek().kind != TokenKind::Fn) {
      throw CompileError(formatDiagnostic(
          peek().location, "expected function declaration after '" +
                               std::string(ast::functionMarkerSpelling(marker)) + "'"));
    }

    ast::Function function = parseFunction();
    // A declaration's location is its first token, marked or not, so a diagnostic about the
    // function points at the same column either way. A `/ASSUMES:` line is not part of it, as
    // a test's `@target` and `/INV:` lines are not.
    function.location = declarationStart;
    function.marker = marker;
    return function;
  }

  // `@target`, a `/INV: <invariant>` line, then `test name() { ... }`. The test becomes a void, parameterless function named
  // `<name>_test`; the type checker enforces the rules that need the rest of the module.
  ast::Function Parser::parseTest() {
    expect(TokenKind::At, "expected '@' before test target");
    const Token& target = expect(TokenKind::Identifier, "expected test target name after '@'");

    // Exactly one `/INV:` line, between `@target` and `test`, states the invariant the test covers.
    if (peek().kind != TokenKind::Invariant) {
      throw CompileError(formatDiagnostic(peek().location,
                                          "'@" + target.text +
                                              "' must be followed by a '/INV:' line stating the "
                                              "invariant the test covers"));
    }
    const Token& invariant = advance();
    if (invariant.location.line != target.location.line + 1) {
      throw CompileError(formatDiagnostic(invariant.location, "'/INV:' must be on the line after '@" +
                                                                  target.text + "'"));
    }
    if (peek().kind == TokenKind::Invariant) {
      throw CompileError(formatDiagnostic(
          peek().location,
          "a test states exactly one invariant; expected 'test' after the '/INV:' line"));
    }
    const Token& testToken = expect(TokenKind::Test, "expected 'test' after the '/INV:' line");
    if (testToken.location.line != invariant.location.line + 1) {
      throw CompileError(
          formatDiagnostic(testToken.location, "'test' must be on the line after '/INV:'"));
    }
    const Token& name = expect(TokenKind::Identifier, "expected test name");
    if (peek().kind == TokenKind::Less) {
      throw CompileError(formatDiagnostic(
          peek().location, "test '" + name.text + "' cannot declare type parameters"));
    }

    const Token& openParen = expect(TokenKind::LeftParen, "expected '(' after test name");
    if (peek().kind != TokenKind::RightParen) {
      throw CompileError(formatDiagnostic(openParen.location,
                                          "test '" + name.text + "' cannot declare parameters"));
    }
    expect(TokenKind::RightParen, "expected ')' after '('");
    if (peek().kind == TokenKind::Arrow) {
      throw CompileError(formatDiagnostic(
          peek().location, "test '" + name.text + "' cannot declare a return type"));
    }

    ast::Function function;
    function.name = name.text + "_test";
    function.location = testToken.location;
    function.returnType = Type::voidType();
    function.test = ast::TestDecl{name.text, name.location, target.text, target.location};

    const std::unordered_set<std::string> savedTypeParams = std::move(typeParamsInScope_);
    typeParamsInScope_.clear();
    bodyCanReturnInvalidInput_ = false;
    function.body = parseBlock();
    function.canReturnInvalidInput = bodyCanReturnInvalidInput_;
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
