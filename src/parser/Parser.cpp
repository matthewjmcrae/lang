#include "noria/Parser.hpp"

#include "noria/Diagnostic.hpp"

#include <cstddef>
#include <sstream>
#include <string_view>

namespace noria {

  // take in Tokens[] return the root of a fully built AST
  Parser::Parser(std::span<const Token> tokens) : tokens_(tokens) {}

  // parse order is module -> functions[]/structs[]/imports[] -> parameters[] -> block ->
  // statements[] -> expressions[]
  ast::Module Parser::parseModule() {
    ast::Module module;
    bool seenNonImportDecl = false;

    for (std::size_t index{}; index + 1 < tokens_.size(); ++index) {
      if (tokens_[index].kind == TokenKind::Struct &&
          tokens_[index + 1].kind == TokenKind::Identifier) {
        structNames_.insert(tokens_[index + 1].text);
      }
    }

    while (peek().kind != TokenKind::End) {
      if (peek().kind == TokenKind::Import) {
        if (seenNonImportDecl) {
          throw CompileError(
              formatDiagnostic(peek().location, "imports must appear before other declarations"));
        }
        module.imports.push_back(parseImportDecl());
        continue;
      }

      if (peek().kind == TokenKind::Fn) {
        seenNonImportDecl = true;
        module.functions.push_back(parseFunction());
        continue;
      }

      if (peek().kind == TokenKind::Struct) {
        seenNonImportDecl = true;
        module.structs.push_back(parseStructDecl());
        continue;
      }

      throw CompileError(
          formatDiagnostic(peek().location, "expected function or struct declaration"));
    }

    return module;
  }

  // utility functions to handle traversing the input
  const Token& Parser::peek(std::size_t offset) const {
    if (offset == 0 && splitRemainder_ != nullptr) [[unlikely]]
      return *splitRemainder_;

    const auto position = index_ + offset;

    if (position >= tokens_.size())
      return tokens_.back();

    return tokens_[position];
  }

  const Token& Parser::advance() {
    const Token& current = peek();
    if (current.kind != TokenKind::End)
      ++index_;
    // Consuming a split remainder finishes its token. A remainder is never End.
    splitRemainder_ = nullptr;
    return current;
  }

  bool Parser::match(TokenKind kind) {
    if (peek().kind != kind)
      return false;

    advance();
    return true;
  }

  const Token& Parser::expect(TokenKind kind, std::string_view message) {
    if (peek().kind == kind)
      return advance();

    std::ostringstream out;
    out << message << ", got '" << peek().text << "' (" << tokenKindName(peek().kind) << ")";
    throw CompileError(formatDiagnostic(peek().location, out.str()));
  }

  Parser::Position Parser::currentPosition() const {
    return Position{index_, splitRemainder_};
  }

  void Parser::rewind(Position saved) {
    index_ = saved.tokenIndex;
    splitRemainder_ = saved.splitRemainder;
  }

} // namespace noria
