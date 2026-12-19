// Hoare-partition quicksort of N pseudo-random integers.
// BENCH_SIZE comes from the generated bench_size.h.
#include <cstdint>
#include <iostream>
#include <utility>
#include <vector>

#include "bench_size.h"

struct Lcg {
  std::uint32_t state;
  int next() {
    state = state * 1103515245u + 12345u;
    return static_cast<int>((state >> 16) & 32767u);
  }
};

static int partition(std::vector<int>& a, int lo, int hi) {
  const int pivot = a[lo + (hi - lo) / 2];
  int i = lo - 1;
  int j = hi + 1;
  for (;;) {
    do {
      ++i;
    } while (a[i] < pivot);
    do {
      --j;
    } while (a[j] > pivot);
    if (i >= j) {
      return j;
    }
    std::swap(a[i], a[j]);
  }
}

static void quicksort(std::vector<int>& a, int lo, int hi) {
  if (lo < hi) {
    const int p = partition(a, lo, hi);
    quicksort(a, lo, p);
    quicksort(a, p + 1, hi);
  }
}

int main() {
  const int n = BENCH_SIZE;
  std::vector<int> a;
  a.reserve(n);
  Lcg rng{42};
  for (int i = 0; i < n; ++i) {
    const int high = rng.next();
    a.push_back((high << 15) | rng.next());
  }

  quicksort(a, 0, static_cast<int>(a.size()) - 1);

  std::uint32_t hash = 0;
  for (int x : a) {
    hash = hash * 31u + static_cast<std::uint32_t>(x);
  }
  std::cout << a.front() << ' ' << a.back() << ' ' << static_cast<std::int32_t>(hash) << '\n';
  return 0;
}
