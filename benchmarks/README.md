# Runtime benchmarks

Each folder holds one program in Noria (`main.noria`), C++ (`main.cpp`) and Rust (`main.rs`), a `bench.json` manifest, and the expected output for each size tier. Run them with `just bench-runtime`; [docs/BENCHMARKS.md](../docs/BENCHMARKS.md) explains the method, how to read results, and how to add a benchmark or a language.

| Benchmark | What it exercises | Sizes (N) | Known failures |
| --- | --- | --- | --- |
| [`bst_map`](bst_map/) | Ordered map: N upserts of pseudo-random keys, N/2 removals, N lookups. | small 10,000, default 600,000, large 2,000,000 | Noria default/large at O0 |
| [`fib_recursive`](fib_recursive/) | Naive doubly recursive Fibonacci: function call overhead and recursion. | small 25, default 40, large 43 | — |
| [`hashmap_count`](hashmap_count/) | Count occurrences of N pseudo-random keys (about N/8 distinct) in a hash map, then do N lookups: hashing, probing and resizing. | small 10,000, default 2,000,000, large 8,000,000 | Noria large; Noria default/large at O0 |
| [`nbody`](nbody/) | Five-body planetary simulation: f64 arithmetic, sqrt and small fixed-size data. | small 1,000, default 5,000,000, large 20,000,000 | — |
| [`primes_trial`](primes_trial/) | Count primes up to N by trial division: integer division, remainder and branches. | small 20,000, default 3,000,000, large 10,000,000 | — |
| [`priority_queue`](priority_queue/) | Binary min-heap: push N pseudo-random integers, then pop them all in order. | small 10,000, default 2,000,000, large 8,000,000 | Noria default/large at O0 |
| [`sequence_push_pop`](sequence_push_pop/) | Growable vector used as a stack: N pseudo-random pushes and pops, then an indexed pass over what is left. | small 10,000, default 30,000,000, large 100,000,000 | Noria default/large at O0 |
| [`sieve`](sieve/) | Sieve of Eratosthenes up to N: sequential and strided writes to a growable buffer. | small 100,000, default 50,000,000, large 200,000,000 | Noria default/large at O0 |
| [`sort_quicksort`](sort_quicksort/) | Hand-written Hoare quicksort of N pseudo-random integers: swaps, comparisons and recursion. | small 10,000, default 3,000,000, large 10,000,000 | Noria default/large at O0 |
| [`string_build`](string_build/) | Build lines from N pseudo-randomly chosen words, hashing each line's bytes once it passes 60 bytes: string append and byte indexing. | small 10,000, default 10,000,000, large 40,000,000 | — |

## Differences between the versions

Every version computes the same result from the same input data. Where the languages' idioms or Noria's current limits make the code differ, the manifest's `notes` record it:

- **`bst_map`:** Each language uses its standard ordered map: Noria Dictionary<i32, i32, bst> (a binary search tree), C++ std::map (red-black tree), Rust BTreeMap (B-tree). The sum of values must fit in i32, so N is at most about 2,000,000.
- **`hashmap_count`:** Each language uses its standard hash map with its default hasher: Noria Dictionary<i32, i32, flat_map> (open addressing), C++ std::unordered_map (separate chaining), Rust std::collections::HashMap (SwissTable with SipHash-1-3). The hasher and table design differ on purpose: this is what a program in each language gets by default.
- **`nbody`:** C++ and Rust keep an array of Body structs. Noria cannot yet store structs in a Sequence or array, so it keeps one Sequence<f64> per field (struct of arrays); switch it to structs when the language allows. All three evaluate floating-point expressions in the same order, without FMA contraction (C++ builds with -ffp-contract=off). Energies print as trunc(e * 1e9) so the output does not depend on float formatting.
- **`primes_trial`:** Replaces Collatz, which needs 64-bit integers: chains starting below 1,000,000 reach about 5.7e10. Noria's i32 % and / also check for division by zero and INT_MIN / -1 at runtime.
- **`priority_queue`:** Noria std::heap over Sequence<i32, arr>; C++ std::priority_queue with std::greater; Rust BinaryHeap<Reverse<i32>>. The checksum is a wrapping 31-multiplier hash of the pop order.
- **`sequence_push_pop`:** Noria Sequence<i32, arr>, C++ std::vector<int>, Rust Vec<i32>; all start empty and grow on demand.
- **`sieve`:** One byte per flag in every language (C++ uses std::vector<std::uint8_t>, not the bit-packed std::vector<bool>). Noria fills its Sequence with N pushes because [T] arrays cannot be allocated at a runtime size; C++ and Rust allocate zeroed storage in one call. Noria and Rust bounds-check each index; C++ operator[] does not.
- **`sort_quicksort`:** All three use the same hand-written quicksort rather than std::sort / slice::sort_unstable, so this measures code generation for the same algorithm, not library sort quality. The checksum is a wrapping 31-multiplier hash of the sorted order.
- **`string_build`:** Noria str is an immutable heap C string: each `line = line + word` allocates a new string and frees the old one, and indexing a [str] array clones the element. C++ std::string += and Rust String::push_str append in place and reuse capacity after clear(). This gap is what Noria's string representation work (#12) should close.

Shared by all benchmarks:

- Input data comes from the same 32-bit LCG, written idiomatically in each language: a `Lcg` struct with a method in C++ and Rust; `lcg_next` / `lcg_bits` helper functions in Noria, which has no methods or globals yet.
- Hashes and checksums use explicitly wrapping 32-bit arithmetic: Noria's `i32` wraps, C++ uses `std::uint32_t`, Rust uses `wrapping_mul` / `wrapping_add`.
- Noria and Rust check array, sequence and slice indexes at run time; C++ `operator[]` does not. This is deliberate: it is part of what each language costs by default.
- `bench_size()` (Noria), `BENCH_SIZE` from `bench_size.h` (C++) and `BENCH_SIZE` from `bench_size.rs` (Rust) are generated by the runner; they are not checked in.

This file is generated from the manifests; regenerate it when you add or change a benchmark.
