// Checks tests/fuzz/noria.dict against the lexer, so the fuzzing dictionary cannot drift from
// the language. Run as: fuzz_dictionary_test <path to noria.dict>
//
// Every entry is `label="text"`. The label prefix says what the entry is:
//   kw_    a keyword: the set of these must equal the lexer's keyword table
//   op_    an operator or punctuation: must lex to one such token, and every such token kind
//          must have an entry
//   name_  any other name worth inserting whole: must lex to one identifier

#include "noria/Diagnostic.hpp"
#include "noria/Lexer.hpp"
#include "noria/Token.hpp"

#include <cstdlib>
#include <fstream>
#include <iostream>
#include <stddef.h>
#include <stdint.h>
#include <string>
#include <string_view>
#include <vector>

namespace {

  uint32_t failures = 0;

  void fail(std::string_view message, std::string_view detail) {
    std::cerr << "FAIL: " << message << ": " << detail << '\n';
    ++failures;
  }

  struct DictionaryEntry {
    std::string label;
    std::string text;
  };

  // Reads `label="text"` lines. Blank lines and lines starting with '#' are skipped. The
  // dictionary needs no escapes, so a backslash or an inner quote is reported as malformed.
  std::vector<DictionaryEntry> readDictionary(const char* path) {
    std::vector<DictionaryEntry> entries;
    std::ifstream file(path);
    if (!file) {
      fail("cannot open dictionary", path);
      return entries;
    }

    std::string line;
    while (std::getline(file, line)) {
      if (line.empty() || line.front() == '#') {
        continue;
      }
      const size_t equals = line.find("=\"");
      const bool wellFormed = equals != std::string::npos && equals > 0 && line.back() == '"' &&
                              line.size() > equals + 3 &&
                              line.find_first_of("\"\\", equals + 2) == line.size() - 1;
      if (!wellFormed) {
        fail("malformed dictionary line", line);
        continue;
      }
      entries.push_back({line.substr(0, equals), line.substr(equals + 2, line.size() - equals - 3)});
    }
    return entries;
  }

  // The single token `text` lexes to, or Unknown if it is not exactly one token.
  noria::Token lexSingleToken(const std::string& text) {
    try {
      std::vector<noria::Token> tokens = noria::Lexer(text).lex();
      // lex() always appends an End token.
      if (tokens.size() == 2) {
        return tokens.front();
      }
    } catch (const noria::CompileError&) {
    }
    return noria::Token{noria::TokenKind::Unknown, {}, {}};
  }

  bool isKeywordKind(noria::TokenKind kind) {
    for (const auto& [spelling, keywordKind] : noria::lexerKeywords()) {
      if (keywordKind == kind) {
        return true;
      }
    }
    return false;
  }

  // Kinds whose text is open-ended, so no dictionary entry can stand for them.
  bool isOpenEndedKind(noria::TokenKind kind) {
    return kind == noria::TokenKind::End || kind == noria::TokenKind::Identifier ||
           kind == noria::TokenKind::Integer || kind == noria::TokenKind::Float ||
           kind == noria::TokenKind::String || kind == noria::TokenKind::Unknown;
  }

  bool hasEntry(const std::vector<DictionaryEntry>& entries, std::string_view prefix,
                std::string_view text) {
    for (const DictionaryEntry& entry : entries) {
      if (entry.label.starts_with(prefix) && entry.text == text) {
        return true;
      }
    }
    return false;
  }

} // namespace

int main(int argc, char** argv) {
  if (argc != 2) {
    std::cerr << "usage: fuzz_dictionary_test <path to noria.dict>\n";
    return EXIT_FAILURE;
  }

  const std::vector<DictionaryEntry> entries = readDictionary(argv[1]);

  // TokenKind::Unknown is the last enumerator, so this indexes every kind before it.
  const uint32_t kindCount = static_cast<uint32_t>(noria::TokenKind::Unknown);
  std::vector<bool> operatorKindListed(kindCount, false);

  for (const DictionaryEntry& entry : entries) {
    const noria::Token token = lexSingleToken(entry.text);

    if (entry.label.starts_with("kw_")) {
      bool inLexerTable = false;
      for (const auto& [spelling, kind] : noria::lexerKeywords()) {
        inLexerTable = inLexerTable || spelling == entry.text;
      }
      if (!inLexerTable) {
        fail("dictionary keyword is not a keyword in the lexer", entry.text);
      }
    } else if (entry.label.starts_with("op_")) {
      if (isOpenEndedKind(token.kind) || isKeywordKind(token.kind)) {
        fail("dictionary operator does not lex to one operator token", entry.text);
      } else {
        operatorKindListed[static_cast<uint32_t>(token.kind)] = true;
      }
    } else if (entry.label.starts_with("name_")) {
      if (token.kind != noria::TokenKind::Identifier || token.text != entry.text) {
        fail("dictionary name does not lex to that identifier", entry.text);
      }
    } else {
      fail("dictionary label must start with kw_, op_ or name_", entry.label);
    }
  }

  for (const auto& [spelling, kind] : noria::lexerKeywords()) {
    if (!hasEntry(entries, "kw_", spelling)) {
      fail("lexer keyword has no kw_ entry in the dictionary", spelling);
    }
  }

  for (uint32_t index = 0; index < kindCount; ++index) {
    const noria::TokenKind kind = static_cast<noria::TokenKind>(index);
    if (!isOpenEndedKind(kind) && !isKeywordKind(kind) && !operatorKindListed[index]) {
      fail("token kind has no op_ entry in the dictionary", noria::tokenKindName(kind));
    }
  }

  if (failures != 0) {
    std::cerr << failures << " fuzz dictionary test failure(s)\n";
    return EXIT_FAILURE;
  }

  return EXIT_SUCCESS;
}
