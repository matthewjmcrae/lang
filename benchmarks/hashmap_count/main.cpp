// Count occurrences of N pseudo-random keys, then look up N more.
// BENCH_SIZE comes from the generated bench_size.h.
#include <cstdint>
#include <iostream>
#include <unordered_map>

#include "bench_size.h"

struct Lcg {
  std::uint32_t state;
  int next() {
    state = state * 1103515245u + 12345u;
    return static_cast<int>((state >> 16) & 32767u);
  }
  int next30() {
    const int high = next();
    return (high << 15) | next();
  }
};

int main() {
  const int n = BENCH_SIZE;
  const int key_space = n / 8 + 1;
  std::unordered_map<int, int> counts;
  Lcg rng{42};

  for (int i = 0; i < n; ++i) {
    ++counts[rng.next30() % key_space];
  }

  int found = 0;
  for (int j = 0; j < n; ++j) {
    const auto it = counts.find(rng.next30() % (key_space * 2));
    if (it != counts.end()) {
      found += it->second;
    }
  }

  std::cout << counts.size() << ' ' << found << '\n';
  return 0;
}
