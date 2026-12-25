// Build lines from pseudo-randomly chosen words; hash each line's bytes when it
// passes 60 bytes. BENCH_SIZE comes from the generated bench_size.h.
#include <array>
#include <cstdint>
#include <iostream>
#include <string>
#include <string_view>

#include "bench_size.h"

struct Lcg {
  std::uint32_t state;
  int next() {
    state = state * 1103515245u + 12345u;
    return static_cast<int>((state >> 16) & 32767u);
  }
};

static std::uint32_t hash_bytes(std::uint32_t hash, const std::string& line) {
  for (unsigned char c : line) {
    hash = hash * 31u + c;
  }
  return hash;
}

int main() {
  constexpr std::array<std::string_view, 16> words{
      "alpha", "bravo", "charlie", "delta", "echo",     "foxtrot", "golf",  "hotel",
      "india", "juliett", "kilo",  "lima",  "mike", "november", "oscar", "papa"};
  std::string line;
  int lines = 0;
  std::uint32_t hash = 0;
  Lcg rng{42};
  for (int i = 0; i < BENCH_SIZE; ++i) {
    line += words[rng.next() & 15];
    if (line.size() > 60) {
      hash = hash_bytes(hash, line);
      ++lines;
      line.clear();
    }
  }
  hash = hash_bytes(hash, line);
  std::cout << lines << ' ' << static_cast<std::int32_t>(hash) << '\n';
  return 0;
}
