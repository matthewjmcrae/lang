#pragma once

#include "noria/Token.hpp"

#include <optional>
#include <string_view>
#include <vector>

namespace noria {

  class Lexer {
  public:
    explicit Lexer(std::string_view source, std::string file = {});

    std::vector<Token> lex();

  private:
    char peek(std::size_t offset = 0) const;
    char advance();
    bool isAtEnd() const;
    void skipWhitespace();
    void skipLineComment();
    Token makeToken(TokenKind kind, std::string text, SourceLocation location) const;
    Token lexToken();
    Token lexIdentifierOrKeyword();
    Token lexNumber();
    Token lexString();
    Token lexMarkedLine(std::string_view marker, TokenKind kind, std::string_view emptyMessage);
    std::optional<Token> tryLexTwoCharacterToken(SourceLocation start);
    std::optional<Token> tryLexSingleCharacterToken(SourceLocation start);

    std::string_view source_;
    std::string file_;
    std::size_t index_ = 0;
    SourceLocation location_;
  };

} // namespace noria
