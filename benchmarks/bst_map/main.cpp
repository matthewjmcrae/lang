// Ordered map: N upserts, N/2 removals, N lookups of pseudo-random keys.
// BENCH_SIZE comes from the generated bench_size.h.
#include <cstdint>
#include <iostream>
#include <map>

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
  std::map<int, int> tree;

  Lcg rng{42};
  for (int i = 0; i < n; ++i) {
    tree[rng.next30()] = i % 1000;
  }

  // Replay the first half of the keys and remove them.
  rng = Lcg{42};
  for (int i = 0; i < n / 2; ++i) {
    tree.erase(rng.next30());
  }

  // Replay every key and sum what is still present.
  int sum = 0;
  rng = Lcg{42};
  for (int i = 0; i < n; ++i) {
    const auto it = tree.find(rng.next30());
    if (it != tree.end()) {
      sum += it->second;
    }
  }

  std::cout << tree.size() << ' ' << sum << '\n';
  return 0;
}
