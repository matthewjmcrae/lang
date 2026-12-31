#include "noria/Parser.hpp"

#include "noria/Diagnostic.hpp"

#include <cstddef>
#include <memory>
#include <optional>
#include <string>
#include <string_view>
#include <utility>
#include <vector>

namespace noria {

  std::vector<std::unique_ptr<ast::Statement>> Parser::parseBlock() {
    std::vector<std::unique_ptr<ast::Statement>> statements;
    expect(TokenKind::LeftBrace, "expected block");

    while (!match(TokenKind::RightBrace)) {
      // consume statements until we hit an '}'
      if (peek().kind == TokenKind::End) {
        throw CompileError(formatDiagnostic(peek().location, "unterminated function body"));
      }
      statements.push_back(parseStatement());
    }

    return statements;
  }

  std::unique_ptr<ast::Statement> Parser::parseStatement() {
    if (peek().kind == TokenKind::Return) {
      return parseReturnStatement();
    }

    if (peek().kind == TokenKind::Let) {
      return parseLetStatement();
    }

    if (auto localDeclaration = tryParseLocalDeclarationStatement()) {
      return localDeclaration;
    }

    if (auto assignment = tryParseAssignmentStatement()) {
      return assignment;
    }

    if (peek().kind == TokenKind::If) {
      return parseIfStatement();
    }

    if (peek().kind == TokenKind::While) {
      return parseWhileStatement();
    }

    if (peek().kind == TokenKind::For) {
      return parseForStatement();
    }

    if (peek().kind == TokenKind::Break) {
      return parseBreakStatement();
    }

    if (peek().kind == TokenKind::Continue) {
      return parseContinueStatement();
    }

    if (isExpressionStatementStart()) {
      return parseExpressionStatement();
    }

    throw CompileError(formatDiagnostic(peek().location, "expected statement"));
  }

  std::unique_ptr<ast::Statement> Parser::parseReturnStatement() {
    const Token& returnToken = advance();
    if (match(TokenKind::Semicolon)) {
      return std::make_unique<ast::ReturnStatement>(nullptr, returnToken.location);
    }
    auto expression = parseExpression();
    expect(TokenKind::Semicolon, "expected ';' after return expression");
    return std::make_unique<ast::ReturnStatement>(std::move(expression), returnToken.location);
  }

  std::unique_ptr<ast::Statement> Parser::parseLetStatement() {
    const Token& letToken = advance();

    std::string name;
    std::optional<Type> declaredType;
    std::unique_ptr<ast::Expression> initializer;

    if (peek().kind == TokenKind::Identifier && peek(1).kind == TokenKind::Equal) {
      const Token& nameToken = advance();
      name = nameToken.text;
      advance();
      initializer = parseExpression();
    } else if (isTypedBindingStart()) {
      TypedBinding binding = parseTypedBinding("expected variable name", "expected variable type");
      name = std::move(binding.name);
      declaredType = std::move(binding.type);
      if (match(TokenKind::Equal)) {
        initializer = parseExpression();
      }
    } else if (peek().kind == TokenKind::Identifier && peek(1).kind == TokenKind::Semicolon) {
      const Token& nameToken = advance();
      throw CompileError(
          formatDiagnostic(nameToken.location, "local declaration '" + nameToken.text +
                                                   "' requires a type or initializer"));
    } else {
      const Token& nameToken = expect(TokenKind::Identifier, "expected identifier");
      throw CompileError(
          formatDiagnostic(nameToken.location, "local declaration '" + nameToken.text +
                                                   "' requires a type or initializer"));
    }

    if (!declaredType && !initializer) {
      throw CompileError(
          formatDiagnostic(letToken.location, "local declaration requires a type or initializer"));
    }

    expect(TokenKind::Semicolon, "expected ';' after variable declaration");
    return std::make_unique<ast::LetStatement>(std::move(name), std::move(declaredType),
                                               std::move(initializer), letToken.location);
  }

  std::unique_ptr<ast::Statement> Parser::parseIfStatement() {
    const Token& ifToken = advance();
    const bool savedStructLiteralAllowed = structLiteralAllowed_;
    structLiteralAllowed_ = false;
    auto condition = parseExpression();
    structLiteralAllowed_ = savedStructLiteralAllowed;
    auto thenBlock = parseBlock();

    std::vector<std::unique_ptr<ast::Statement>> elseBranch;
    if (match(TokenKind::Else)) {
      if (peek().kind == TokenKind::If) {
        elseBranch.push_back(parseStatement());
      } else {
        elseBranch = parseBlock();
      }
    }

    return std::make_unique<ast::IfStatement>(std::move(condition), std::move(thenBlock),
                                              std::move(elseBranch), ifToken.location);
  }

  std::unique_ptr<ast::Statement> Parser::parseWhileStatement() {
    const Token& whileToken = advance();
    const bool savedStructLiteralAllowed = structLiteralAllowed_;
    structLiteralAllowed_ = false;
    auto condition = parseExpression();
    structLiteralAllowed_ = savedStructLiteralAllowed;
    auto body = parseBlock();
    return std::make_unique<ast::WhileStatement>(std::move(condition), std::move(body),
                                                 whileToken.location);
  }

  // `for init; condition; step { body }`, with no parentheses. Every clause may be omitted, but
  // both `;` are required.
  std::unique_ptr<ast::Statement> Parser::parseForStatement() {
    const Token& forToken = advance();
    auto init = parseForInit();

    std::unique_ptr<ast::Expression> condition;
    if (peek().kind != TokenKind::Semicolon) {
      condition = parseExpression();
    }
    expect(TokenKind::Semicolon, "expected ';' after for-loop condition");

    auto step = parseForStep();
    auto body = parseBlock();
    return std::make_unique<ast::ForStatement>(std::move(init), std::move(condition),
                                               std::move(step), std::move(body),
                                               forToken.location);
  }

  // Parses the initializer clause and its `;`. Returns null when the clause is omitted.
  std::unique_ptr<ast::Statement> Parser::parseForInit() {
    if (match(TokenKind::Semicolon)) {
      return nullptr;
    }
    if (peek().kind == TokenKind::Let) {
      return parseLetStatement();
    }
    if (auto assignment = tryParseAssignmentStatement()) {
      return assignment;
    }
    throw CompileError(formatDiagnostic(
        peek().location, "expected 'let' declaration or assignment as for-loop initializer"));
  }

  // Parses the step clause, which has no `;` and ends at the `{` of the body. Returns null when
  // the clause is omitted.
  std::unique_ptr<ast::Statement> Parser::parseForStep() {
    if (peek().kind == TokenKind::LeftBrace) {
      return nullptr;
    }

    // The body's `{` follows the step, so `i = n {` must not start a struct literal.
    const bool savedStructLiteralAllowed = structLiteralAllowed_;
    structLiteralAllowed_ = false;
    std::unique_ptr<ast::Statement> step = tryParseAssignment();
    if (!step && isExpressionStatementStart()) {
      const Token& start = peek();
      step = std::make_unique<ast::ExpressionStatement>(parseExpression(), start.location);
    }
    structLiteralAllowed_ = savedStructLiteralAllowed;

    if (!step) {
      throw CompileError(
          formatDiagnostic(peek().location, "expected assignment or call as for-loop step"));
    }
    return step;
  }

  std::unique_ptr<ast::Statement> Parser::parseBreakStatement() {
    const Token& breakToken = advance();
    expect(TokenKind::Semicolon, "expected ';' after 'break'");
    return std::make_unique<ast::BreakStatement>(breakToken.location);
  }

  std::unique_ptr<ast::Statement> Parser::parseContinueStatement() {
    const Token& continueToken = advance();
    expect(TokenKind::Semicolon, "expected ';' after 'continue'");
    return std::make_unique<ast::ContinueStatement>(continueToken.location);
  }

  std::unique_ptr<ast::Statement> Parser::parseExpressionStatement() {
    const Token& start = peek();
    auto expression = parseExpression();
    expect(TokenKind::Semicolon, "expected ';' after expression");
    return std::make_unique<ast::ExpressionStatement>(std::move(expression), start.location);
  }

  bool Parser::isExpressionStatementStart() const {
    return peek().kind == TokenKind::LeftParen || peek().kind == TokenKind::Minus ||
           peek().kind == TokenKind::Bang || peek().kind == TokenKind::Tilde ||
           peek().kind == TokenKind::True || peek().kind == TokenKind::False ||
           peek().kind == TokenKind::Integer || peek().kind == TokenKind::Float ||
           peek().kind == TokenKind::String ||
           (peek().kind == TokenKind::Identifier && peek(1).kind == TokenKind::LeftParen);
  }

  std::unique_ptr<ast::Statement> Parser::tryParseLocalDeclarationStatement() {
    if (!isTypedBindingStart()) {
      return nullptr;
    }

    const SourceLocation location = peek().location;
    TypedBinding binding = parseTypedBinding("expected variable name", "expected variable type");
    std::unique_ptr<ast::Expression> initializer;
    if (match(TokenKind::Equal)) {
      initializer = parseExpression();
    }
    expect(TokenKind::Semicolon, "expected ';' after variable declaration");
    return std::make_unique<ast::LetStatement>(std::move(binding.name),
                                               std::make_optional(std::move(binding.type)),
                                               std::move(initializer), location);
  }

  bool Parser::isTypedBindingStart() const {
    return peek().kind == TokenKind::LeftBracket ||
           (peek().kind == TokenKind::Identifier &&
            (peek(1).kind == TokenKind::Colon || peek(1).kind == TokenKind::Less));
  }

  bool Parser::shouldParseTypeFirstBinding() const {
    if (peek().kind == TokenKind::LeftBracket) {
      return true;
    }

    if (peek().kind != TokenKind::Identifier) {
      return false;
    }

    if (peek(1).kind == TokenKind::Less) {
      return true;
    }

    if (peek(1).kind != TokenKind::Colon || !isClearSimpleTypeName(peek().text)) {
      return false;
    }

    // `let i: i32` inside `fn f<I>(...)` would otherwise parse as type-first because `I`
    // lowercases to `i` and is a type parameter. Prefer name-first when both sides are types.
    return peek(2).kind != TokenKind::Identifier || !isClearSimpleTypeName(peek(2).text);
  }

  Parser::TypedBinding Parser::parseTypedBinding(std::string_view nameMessage,
                                                 std::string_view typeMessage) {
    if (shouldParseTypeFirstBinding()) {
      Type type = parseTypeAnnotation(typeMessage);
      expect(TokenKind::Colon, "expected ':' after type");
      const Token& name = expect(TokenKind::Identifier, nameMessage);
      return TypedBinding{name.text, std::move(type), name.location};
    }

    const Token& name = expect(TokenKind::Identifier, nameMessage);
    expect(TokenKind::Colon, "expected ':' after name");
    Type type = parseTypeAnnotation(typeMessage);
    return TypedBinding{name.text, std::move(type), name.location};
  }

  std::unique_ptr<ast::Statement> Parser::tryParseAssignmentStatement() {
    auto assignment = tryParseAssignment();
    if (assignment) {
      expect(TokenKind::Semicolon, "expected ';' after assignment");
    }
    return assignment;
  }

  // Parses `place = expression` without a terminator, for callers that end an assignment with
  // something other than `;`. Returns null, consuming nothing, when no assignment starts here.
  std::unique_ptr<ast::Statement> Parser::tryParseAssignment() {
    if (peek().kind != TokenKind::Identifier) {
      return nullptr;
    }

    const TokenKind nextKind = peek(1).kind;
    if (nextKind != TokenKind::Equal && nextKind != TokenKind::LeftBracket &&
        nextKind != TokenKind::Dot && nextKind != TokenKind::LeftParen) {
      return nullptr;
    }

    const Token& start = peek();
    const std::size_t savedIndex = index_;
    auto lhs = parsePostfix();
    if (peek().kind == TokenKind::Equal) {
      advance();
      auto rhs = parseExpression();
      return std::make_unique<ast::AssignmentStatement>(std::move(lhs), std::move(rhs),
                                                        start.location);
    }

    index_ = savedIndex;
    return nullptr;
  }

} // namespace noria
