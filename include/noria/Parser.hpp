#pragma once

#include "noria/Ast.hpp"
#include "noria/Token.hpp"
#include "noria/Types.hpp"

#include <deque>
#include <span>
#include <stddef.h>
#include <string>
#include <string_view>
#include <unordered_set>
#include <vector>

namespace noria {

  class Parser {
  public:
    explicit Parser(std::span<const Token> tokens);
    // A copy's splitRemainder_ would point into the original's splitRemainderStorage_.
    Parser(const Parser&) = delete;
    Parser& operator=(const Parser&) = delete;

    ast::Module parseModule();

  private:
    struct TypedBinding {
      std::string name;
      Type type;
      SourceLocation location;
    };

    const Token& peek(std::size_t offset = 0) const;
    const Token& advance();
    bool match(TokenKind kind);
    const Token& expect(TokenKind kind, std::string_view message);

    // Where the parser is in the token stream. Take one before a speculative parse and pass it
    // to rewind() to backtrack. It includes any split token, so a rewind never leaves half of a
    // '>>' behind.
    struct Position {
      size_t tokenIndex;
      const Token* splitRemainder;
    };
    Position currentPosition() const;
    void rewind(Position saved);

    ast::Function parseFunction();
    ast::StructDecl parseStructDecl();
    ast::ImportDecl parseImportDecl();
    std::vector<ast::TypeParameter> parseTypeParameterList();
    std::vector<Type> parseTypeArguments();
    void expectTypeArgumentsClose();
    std::vector<ast::Parameter> parseFunctionParameters();
    std::vector<std::unique_ptr<ast::Statement>> parseBlock();
    std::unique_ptr<ast::Statement> parseStatement();
    std::unique_ptr<ast::Statement> parseReturnStatement();
    std::unique_ptr<ast::Statement> parseLetStatement();
    std::unique_ptr<ast::Statement> parseIfStatement();
    std::unique_ptr<ast::Statement> parseWhileStatement();
    std::unique_ptr<ast::Statement> parseExpressionStatement();
    std::unique_ptr<ast::Statement> tryParseLocalDeclarationStatement();
    std::unique_ptr<ast::Statement> tryParseAssignmentStatement();
    bool isExpressionStatementStart() const;
    bool isTypedBindingStart() const;
    bool isClearSimpleTypeName(std::string_view name) const;
    bool shouldParseTypeFirstBinding() const;
    TypedBinding parseTypedBinding(std::string_view nameMessage, std::string_view typeMessage);
    std::unique_ptr<ast::Expression> parseExpression();
    std::unique_ptr<ast::Expression> parseLogicalOr();
    std::unique_ptr<ast::Expression> parseLogicalAnd();
    std::unique_ptr<ast::Expression> parseEquality();
    std::unique_ptr<ast::Expression> parseComparison();
    std::unique_ptr<ast::Expression> parseBitOr();
    std::unique_ptr<ast::Expression> parseBitXor();
    std::unique_ptr<ast::Expression> parseBitAnd();
    std::unique_ptr<ast::Expression> parseShift();
    std::unique_ptr<ast::Expression> parseAddition();
    std::unique_ptr<ast::Expression> parseMultiplication();
    std::unique_ptr<ast::Expression> parseUnary();
    std::unique_ptr<ast::Expression> parseCast();
    Type parseTypeAnnotation(std::string_view message);
    Type parseTypeArgument(std::string_view message);
    std::unique_ptr<ast::Expression> parsePostfix();
    std::unique_ptr<ast::Expression> parsePrimary();
    std::unique_ptr<ast::Expression> parseParenthesizedExpression();
    std::unique_ptr<ast::Expression> parseIdentifierOrStructLiteral();
    std::unique_ptr<ast::Expression> parseFloatLiteral();
    std::unique_ptr<ast::Expression> parseBoolLiteral(bool value);
    std::unique_ptr<ast::Expression> parseArrayLiteral();
    std::unique_ptr<ast::Expression> parseStructLiteralAfterName(const Token& name,
                                                                 std::vector<Type> typeArgs);
    std::unique_ptr<ast::Expression> tryParseGenericStructLiteral(const Token& name);
    std::vector<ast::StructLiteralField> parseStructLiteralFields();
    std::vector<std::unique_ptr<ast::Expression>> parseCallArguments();
    ast::BinaryOperator binaryOperatorFromToken(TokenKind kind) const;

    std::span<const Token> tokens_;
    std::size_t index_ = 0;
    // When a type argument list ends on the first '>' of a '>>' or '>=' token, the rest of that
    // token ('>' or '=') is the current token in place of tokens_[index_] until it is consumed.
    // tokens_ is never changed, so a rewind to before the split sees the whole token again.
    const Token* splitRemainder_ = nullptr;
    // Owns every split remainder; it grows only when a token is split. A deque keeps references
    // to them valid as more are added: advance() and expect() return references that callers
    // hold, and so does a saved Position.
    std::deque<Token> splitRemainderStorage_;
    bool structLiteralAllowed_ = true;
    std::unordered_set<std::string> typeParamsInScope_;
    std::unordered_set<std::string> structNames_;
  };

} // namespace noria
