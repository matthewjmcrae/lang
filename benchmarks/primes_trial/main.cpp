// Count primes up to N by trial division. BENCH_SIZE comes from the generated bench_size.h.
#include <iostream>

#include "bench_size.h"

static bool is_prime(int n) {
  if (n < 2) {
    return false;
  }
  if (n % 2 == 0) {
    return n == 2;
  }
  for (int d = 3; d * d <= n; d += 2) {
    if (n % d == 0) {
      return false;
    }
  }
  return true;
}

int main() {
  int count = 0;
  int last = 0;
  for (int n = 2; n <= BENCH_SIZE; ++n) {
    if (is_prime(n)) {
      ++count;
      last = n;
    }
  }
  std::cout << count << ' ' << last << '\n';
  return 0;
}
