#include "noria/Lexer.hpp"

#include "noria/Diagnostic.hpp"
#include "noria/HashTable.hpp"

#include <array>
#include <cctype>
#include <sstream>
#include <stddef.h>
#include <string_view>

namespace noria {

  namespace {
    // A line that starts with one of these is not a comment. The rest of the line becomes one
    // token, so the parser can require the line where the language does.
    struct MarkedLine {
      std::string_view marker;
      TokenKind kind;
      std::string_view emptyMessage;
    };

    constexpr std::array<MarkedLine, 2> markedLines{{
        {"/INV:", TokenKind::Invariant, "'/INV:' needs text stating the invariant the test covers"},
        {"/ASSUMES:", TokenKind::Assumes,
         "'/ASSUMES:' needs text stating what the function assumes about its inputs"},
    }};

    const MarkedLine* markedLineAt(std::string_view rest) {
      for (const MarkedLine& line : markedLines) {
        if (rest.starts_with(line.marker)) {
          return &line;
        }
      }
      return nullptr;
    }
  } // namespace


  namespace {

    using TwoCharacterTokens = HashTable<char, TokenKind>;

    [[noreturn]] void throwUnexpectedCharacter(SourceLocation location, char character);
  } // namespace

  Lexer::Lexer(std::string_view source, std::string file)
      : source_(source), file_(std::move(file)) {
    location_.file = file_;
  }

  std::vector<Token> Lexer::lex() {
    std::vector<Token> tokens;

    while (!isAtEnd()) {
      skipWhitespace();
      if (isAtEnd())
        break;

      const char current = peek();
      if (current == '/' && peek(1) == '/') {
        skipLineComment();
        continue;
      }

      if (current == '/') {
        if (const MarkedLine* line = markedLineAt(source_.substr(index_))) {
          tokens.push_back(lexMarkedLine(line->marker, line->kind, line->emptyMessage));
          continue;
        }
      }

      tokens.push_back(lexToken());
    }

    tokens.push_back(makeToken(TokenKind::End, "", location_));
    return tokens;
  }

  Token Lexer::lexToken() {
    const auto start = location_;
    const char current = peek();

    if (std::isalpha(static_cast<unsigned char>(current)) || current == '_') {
      return lexIdentifierOrKeyword();
    }

    if (std::isdigit(static_cast<unsigned char>(current)) ||
        (current == '.' && std::isdigit(static_cast<unsigned char>(peek(1))))) {
      return lexNumber();
    }

    if (current == '"') {
      return lexString();
    }

    if (auto token = tryLexTwoCharacterToken(start)) {
      return *token;
    }

    if (auto token = tryLexSingleCharacterToken(start)) {
      return *token;
    }

    throwUnexpectedCharacter(start, current);
  }

  std::optional<Token> Lexer::tryLexTwoCharacterToken(SourceLocation start) {
    static const HashTable<char, TwoCharacterTokens> twoCharacterTokens = {
        {'-', {{'>', TokenKind::Arrow}}},
        {':', {{':', TokenKind::ColonColon}}},
        {'=', {{'=', TokenKind::EqualEqual}}},
        {'<', {{'=', TokenKind::LessEqual}, {'<', TokenKind::Shl}}},
        {'>', {{'=', TokenKind::GreaterEqual}, {'>', TokenKind::Shr}}},
        {'!', {{'=', TokenKind::BangEqual}}},
        {'&', {{'&', TokenKind::AmpAmp}}},
        {'|', {{'|', TokenKind::PipePipe}}},
    };

    const char current = peek();
    const auto first = twoCharacterTokens.find(current);
    if (first == twoCharacterTokens.end()) {
      return std::nullopt;
    }

    const char next = peek(1);
    const auto second = first->second.find(next);
    if (second == first->second.end()) {
      return std::nullopt;
    }

    advance();
    advance();
    return makeToken(second->second, std::string{current, next}, start);
  }

  std::optional<Token> Lexer::tryLexSingleCharacterToken(SourceLocation start) {
    static const HashTable<char, TokenKind> singleCharacterTokens = {
        {'(', TokenKind::LeftParen},    {')', TokenKind::RightParen}, {'[', TokenKind::LeftBracket},
        {']', TokenKind::RightBracket}, {'{', TokenKind::LeftBrace},  {'}', TokenKind::RightBrace},
        {'.', TokenKind::Dot},          {';', TokenKind::Semicolon},  {',', TokenKind::Comma},
        {':', TokenKind::Colon},        {'=', TokenKind::Equal},      {'+', TokenKind::Plus},
        {'-', TokenKind::Minus},        {'*', TokenKind::Star},       {'/', TokenKind::Slash},
        {'<', TokenKind::Less},         {'>', TokenKind::Greater},    {'!', TokenKind::Bang},
        {'&', TokenKind::Amp},          {'|', TokenKind::Pipe},       {'^', TokenKind::Caret},
        {'~', TokenKind::Tilde},        {'%', TokenKind::Percent},    {'@', TokenKind::At},
        {'?', TokenKind::Question},
    };

    const char current = peek();
    const auto token = singleCharacterTokens.find(current);
    if (token == singleCharacterTokens.end()) {
      return std::nullopt;
    }

    return makeToken(token->second, std::string(1, advance()), start);
  }

  Token Lexer::lexIdentifierOrKeyword() {
    const auto start = location_;

    std::string text{};

    static const HashTable<std::string_view, TokenKind> keywords = {
        {"fn", TokenKind::Fn},           {"util", TokenKind::Fn},
        {"helper", TokenKind::Fn},       {"recfn", TokenKind::Fn},
        {"import", TokenKind::Import},   {"struct", TokenKind::Struct},
        {"return", TokenKind::Return},
        {"let", TokenKind::Let},         {"if", TokenKind::If},
        {"else", TokenKind::Else},       {"while", TokenKind::While},
        {"as", TokenKind::As},           {"impl", TokenKind::Impl},
        {"private", TokenKind::Private}, {"public", TokenKind::Public},
        {"true", TokenKind::True},       {"false", TokenKind::False},
        {"test", TokenKind::Test},       {"invalid_input", TokenKind::InvalidInput},
    };

    while (std::isalnum(static_cast<unsigned char>(peek())) || peek() == '_') {
      char curr = peek();
      if (std::isupper(static_cast<unsigned char>(curr))) {
        curr = static_cast<char>(std::tolower(static_cast<unsigned char>(curr)));
      }
      text.push_back(curr);
      advance();
    }

    //std::string text(source_.substr(startIndex, index_ - startIndex)); inefficient

    if (auto keyword = keywords.find(text); keyword != keywords.end())
      return makeToken(keyword->second, std::move(text), start);

    return makeToken(TokenKind::Identifier, std::move(text), start);
  }

  Token Lexer::lexNumber() {
    const auto start = location_;
    const auto startIndex = index_;

    while (std::isdigit(static_cast<unsigned char>(peek())))
      advance();

    if (peek() == '.') {
      advance();
      while (std::isdigit(static_cast<unsigned char>(peek())))
        advance();

      const std::string text(source_.substr(startIndex, index_ - startIndex));
      return makeToken(TokenKind::Float, text, start);
    }

    return makeToken(TokenKind::Integer,
                     std::string(source_.substr(startIndex, index_ - startIndex)), start);
  }

  Token Lexer::lexString() {
    const auto start = location_;
    advance(); // opening "

    std::string value;
    while (!isAtEnd() && peek() != '"') {
      if (peek() == '\\') {
        advance();
        if (isAtEnd())
          throw CompileError(
              formatDiagnostic(location_, DiagnosticStage::Lexer, "unterminated string literal"));

        switch (peek()) {
        case 'n':
          value.push_back('\n');
          break;
        case 't':
          value.push_back('\t');
          break;
        case '"':
          value.push_back('"');
          break;
        case '\\':
          value.push_back('\\');
          break;
        default:
          throw CompileError(formatDiagnostic(location_, DiagnosticStage::Lexer,
                                              "invalid string escape sequence"));
        }
        advance();
        continue;
      }

      value.push_back(advance());
    }

    if (isAtEnd())
      throw CompileError(
          formatDiagnostic(start, DiagnosticStage::Lexer, "unterminated string literal"));

    advance(); // closing "
    return makeToken(TokenKind::String, std::move(value), start);
  }

  // `/INV: <text>` or `/ASSUMES: <text>` runs to the end of the line, like a comment, but is a
  // token so the parser can require one before each test or `[[assumevalid]]` function. The text
  // keeps its case, unlike identifiers.
  Token Lexer::lexMarkedLine(std::string_view marker, TokenKind kind,
                             std::string_view emptyMessage) {
    const auto start = location_;
    for (size_t index = 0; index < marker.size(); ++index) {
      advance();
    }

    const size_t textStart = index_;
    skipLineComment();
    std::string_view text = source_.substr(textStart, index_ - textStart);
    const size_t first = text.find_first_not_of(" \t\r");
    if (first == std::string_view::npos) {
      throw CompileError(formatDiagnostic(start, DiagnosticStage::Lexer, emptyMessage));
    }
    text = text.substr(first, text.find_last_not_of(" \t\r") - first + 1);
    return makeToken(kind, std::string(text), start);
  }

  // helper functions
  char Lexer::peek(std::size_t offset) const {
    const auto position = index_ + offset;
    if (position >= source_.size())
      return '\0';

    return source_[position];
  }

  char Lexer::advance() {
    const char current = peek();
    ++index_;
    if (current == '\n') {
      ++location_.line;
      location_.column = 1;
    } else
      ++location_.column;

    return current;
  }

  bool Lexer::isAtEnd() const {
    return index_ >= source_.size();
  }

  void Lexer::skipWhitespace() {
    while (!isAtEnd()) {
      const char current = peek();
      if (current == ' ' || current == '\t' || current == '\r' || current == '\n') {
        advance();
        continue;
      }
      break;
    }
  }

  void Lexer::skipLineComment() {
    while (!isAtEnd() && peek() != '\n')
      advance();
  }

  Token Lexer::makeToken(TokenKind kind, std::string text, SourceLocation location) const {
    return Token{kind, std::move(text), location};
  }

  std::string_view tokenKindName(TokenKind kind) {
    static constexpr std::array<std::pair<TokenKind, std::string_view>, 58> names{{
        {TokenKind::End, "end of file"}, {TokenKind::Identifier, "identifier"},
        {TokenKind::Integer, "integer"}, {TokenKind::Float, "float"},
        {TokenKind::String, "string"},   {TokenKind::Import, "import"},
        {TokenKind::Fn, "fn"},           {TokenKind::Struct, "struct"},
        {TokenKind::Return, "return"},   {TokenKind::Arrow, "->"},
        {TokenKind::LeftParen, "("},     {TokenKind::RightParen, ")"},
        {TokenKind::LeftBracket, "["},   {TokenKind::RightBracket, "]"},
        {TokenKind::LeftBrace, "{"},     {TokenKind::RightBrace, "}"},
        {TokenKind::Semicolon, ";"},     {TokenKind::Dot, "."},
        {TokenKind::Let, "let"},         {TokenKind::If, "if"},
        {TokenKind::Else, "else"},       {TokenKind::While, "while"},
        {TokenKind::True, "true"},       {TokenKind::False, "false"},
        {TokenKind::Colon, ":"},         {TokenKind::ColonColon, "::"},
        {TokenKind::Comma, ","},         {TokenKind::Equal, "="},
        {TokenKind::Plus, "+"},          {TokenKind::Minus, "-"},
        {TokenKind::Star, "*"},          {TokenKind::Slash, "/"},
        {TokenKind::EqualEqual, "=="},   {TokenKind::BangEqual, "!="},
        {TokenKind::Less, "<"},          {TokenKind::LessEqual, "<="},
        {TokenKind::Greater, ">"},       {TokenKind::GreaterEqual, ">="},
        {TokenKind::Bang, "!"},          {TokenKind::AmpAmp, "&&"},
        {TokenKind::PipePipe, "||"},     {TokenKind::Amp, "&"},
        {TokenKind::Pipe, "|"},          {TokenKind::Caret, "^"},
        {TokenKind::Tilde, "~"},         {TokenKind::Shl, "<<"},
        {TokenKind::Shr, ">>"},          {TokenKind::Percent, "%"},
        {TokenKind::As, "as"},           {TokenKind::Impl, "impl"},
        {TokenKind::Private, "private"}, {TokenKind::Public, "public"},
        {TokenKind::Test, "test"},       {TokenKind::At, "@"},
        {TokenKind::Invariant, "/INV:"}, {TokenKind::InvalidInput, "INVALID_INPUT"},
        {TokenKind::Question, "?"},      {TokenKind::Assumes, "/ASSUMES:"},
    }};

    for (const auto& [candidate, name] : names) {
      if (candidate == kind) {
        return name;
      }
    }

    return "unknown";
  }

  namespace {

    [[noreturn]] void throwUnexpectedCharacter(SourceLocation location, char character) {
      std::ostringstream message;
      message << "unexpected character '" << character << "'";
      throw CompileError(formatDiagnostic(location, DiagnosticStage::Lexer, message.str()));
    }

  } // namespace
} // namespace noria
