// Naive recursive Fibonacci. BENCH_SIZE comes from the generated bench_size.h.
#include <iostream>

#include "bench_size.h"

static int fib(int n) {
  if (n < 2) {
    return n;
  }
  return fib(n - 1) + fib(n - 2);
}

int main() {
  std::cout << fib(BENCH_SIZE) << '\n';
  return 0;
}
