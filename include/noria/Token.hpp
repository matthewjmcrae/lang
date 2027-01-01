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
    Test,
    At,
    // `/INV: <text>`: the invariant a test covers. The token's text is the trimmed <text>.
    Invariant,
    // `/ASSUMES: <text>`: what an `[[assumevalid]]` function assumes about its inputs. The
    // token's text is the trimmed <text>.
    Assumes,
    // `INVALID_INPUT`, as in `return INVALID_INPUT;`.
    InvalidInput,
    // `?` after a call: return INVALID_INPUT from the current function if the call did.
    Question,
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
