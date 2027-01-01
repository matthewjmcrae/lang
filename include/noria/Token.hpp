#pragma once

#include <stdint.h>
#include <string>
#include <string_view>

namespace noria {

  enum class TokenKind {
    End,
    Identifier,
    Integer,
    Float,
    String,
    Import,
    Fn,
    Struct,
    Return,
    Arrow,
    LeftParen,
    RightParen,
    LeftBracket,
    RightBracket,
    LeftBrace,
    RightBrace,
    Semicolon,
    Dot,
    Let,
    If,
    Else,
    While,
    For,
    Break,
    Continue,
    True,
    False,
    Colon,
    ColonColon,
    Comma,
    Equal,
    Plus,
    Minus,
    Star,
    Slash,
    EqualEqual,
    BangEqual,
    Less,
    LessEqual,
    Greater,
    GreaterEqual,
    Bang,
    AmpAmp,
    PipePipe,
    Amp,
    Pipe,
    Caret,
    Tilde,
    Shl,
    Shr,
    Percent,
    As,
    Impl,
    Private,
    Public,
    Unknown,
  };

  struct SourceLocation {
    std::string file;
    uint32_t line = 1;
    uint32_t column = 1;
  };

  struct Token {
    TokenKind kind = TokenKind::Unknown;
    std::string text;
    SourceLocation location;
  };

  std::string_view tokenKindName(TokenKind kind);

} // namespace noria
