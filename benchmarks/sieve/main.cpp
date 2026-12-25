// Sieve of Eratosthenes up to N. BENCH_SIZE comes from the generated bench_size.h.
#include <cstdint>
#include <iostream>
#include <vector>

#include "bench_size.h"

int main() {
  const int n = BENCH_SIZE;
  std::vector<std::uint8_t> composite(static_cast<std::size_t>(n) + 1, 0);

  for (int p = 2; p * p <= n; ++p) {
    if (!composite[p]) {
      for (int m = p * p; m <= n; m += p) {
        composite[m] = 1;
      }
    }
  }

  int count = 0;
  int last = 0;
  for (int k = 2; k <= n; ++k) {
    if (!composite[k]) {
      ++count;
      last = k;
    }
  }
  std::cout << count << ' ' << last << '\n';
  return 0;
}
