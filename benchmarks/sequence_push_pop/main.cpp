// Growable vector as a stack: N pseudo-random pushes/pops, then an indexed pass.
// BENCH_SIZE comes from the generated bench_size.h.
#include <cstdint>
#include <iostream>
#include <vector>

#include "bench_size.h"

struct Lcg {
  std::uint32_t state;
  int next() {
    state = state * 1103515245u + 12345u;
    return static_cast<int>((state >> 16) & 32767u);
  }
};

int main() {
  std::vector<int> stack;
  int popped = 0;
  Lcg rng{42};
  for (int i = 0; i < BENCH_SIZE; ++i) {
    const int value = rng.next();
    if (value % 4 != 0 || stack.empty()) {
      stack.push_back(value);
    } else {
      popped ^= stack.back();
      stack.pop_back();
    }
  }

  std::uint32_t hash = 0;
  for (std::size_t k = 0; k < stack.size(); ++k) {
    hash = hash * 31u + static_cast<std::uint32_t>(stack[k]);
  }
  std::cout << stack.size() << ' ' << popped << ' ' << static_cast<std::int32_t>(hash) << '\n';
  return 0;
}
