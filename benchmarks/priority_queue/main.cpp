// Binary min-heap: push N pseudo-random integers, then pop them all.
// BENCH_SIZE comes from the generated bench_size.h.
#include <cstdint>
#include <functional>
#include <iostream>
#include <queue>
#include <vector>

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
  std::priority_queue<int, std::vector<int>, std::greater<int>> heap;
  Lcg rng{42};
  for (int i = 0; i < BENCH_SIZE; ++i) {
    heap.push(rng.next30());
  }

  std::uint32_t hash = 0;
  int last = 0;
  while (!heap.empty()) {
    last = heap.top();
    heap.pop();
    hash = hash * 31u + static_cast<std::uint32_t>(last);
  }
  std::cout << last << ' ' << static_cast<std::int32_t>(hash) << '\n';
  return 0;
}
