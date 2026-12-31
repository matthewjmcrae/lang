# Performance engineering

Noria's compiler performance work began with phase measurements, not a presumed hot path. The main finding was that parsing was cheap relative to repeatedly resolving source-written standard-library modules and cloning, checking, and rewriting generic specializations. The implemented response combines bounded process-local caching with less repeated generic work.

This page reports what the committed benchmark measures, attributes the gain to each optimization separately, and states the limits of the measurement. For broader architecture, see [ENGINEERING.md](ENGINEERING.md); for build and test commands, see the [project overview](README.md).

## Reproduce

```sh
just bench-frontend                 # 100 rounds, 5 trials, inputs = examples/basic
just bench-frontend 100 5 <dir>     # rounds, trials, input directory
```

The recipe builds [`bench/noria_bench.cpp`](../bench/noria_bench.cpp) in Release mode in `build-bench/` and writes per-trial timings to `build-bench/bench.csv`. The run reported below is committed in [`bench/results/`](../bench/results/).

This page is about compiler speed. For how fast the programs Noria produces run, compared with C++ and Rust, see [BENCHMARKS.md](BENCHMARKS.md). `just bench` runs both suites; the [benchmark workflow](../.github/workflows/bench.yml) runs it in CI with fewer front-end rounds (20 rounds, 3 trials).

## One compile, phase by phase

`noria --time-phases` prints the wall time of each phase of a single compile to stderr: `lex`, `parse`, `imports` (only when the program imports modules), `typecheck`, `monomorphize`, `ir`, and for `noria build` also `opt -O<n>`, `llc` and `link`. Use it to see where one slow compile spends its time, including how the front end compares with the LLVM backend. It is a diagnostic, not a benchmark: quote numbers from the harness above.

```sh
build/noria build --time-phases -O2 examples/basic/factorial.noria -o build/factorial
```

## What is measured

- **Inputs:** every `.noria` file in `examples/basic`: the 277 accepted programs from the test corpus (all 277 compile). 105 import stdlib modules; 24 declare their own generics. The 170 rejected corpus programs are tests, not benchmark inputs.
- **Timed:** `compileSource(source, StopAfter::Ir)` in-process: lexing, parsing, import resolution, type checking, monomorphization, and LLVM IR text generation. Sources are read into memory before timing starts.
- **Not timed:** the LLVM optimizer and backend (`opt`/`llc`), assembling, linking, process start-up, and file I/O. This is front-end time, not end-to-end build time.
- **Workloads:**
  - *cold:* each input compiled once (277 compilations), with the process cache cleared at the start of the pass.
  - *repeat:* all inputs compiled for 100 rounds in one process (27,700 compilations), cache cleared once at the start. This is a warm-cache, repeated-input workload; it is not how a normal one-shot `noria` invocation runs.
  - *single:* each input compiled once (277 compilations), with the process cache cleared before every input. A `noria` invocation compiles one program and the cache lives only in its process, so this is what one CLI build gets.
- **Configurations:** all workloads run in all four combinations of two switches on `CompileOptions` (defaults = production):
  - `useProcessCache`: the parsed-module and stdlib-specialization LFU caches (including selective admission).
  - `frontierOnlySpecialization`: when off, each monomorphization round also re-checks every specialization emitted in earlier rounds, which reconstructs the pre-worklist cost model. It is a benchmark switch, not the original pre-worklist code.
- **Correctness guard:** every configuration must emit byte-identical IR (compared by hash) for every input in every round, or the benchmark fails.
- **Statistics:** 5 trials with configurations interleaved within each trial, after one untimed warm-up pass; medians are reported, with min/max in the raw results.
- **Environment:** Apple M4 (24 GB), macOS 26.0.1, Apple clang 17.0.0, CMake `Release` (`-O3 -DNDEBUG`), on the commit that added `bench/`.

## Results

Median aggregate time inside `compileSource` (seconds):

| Workload | Neither | Cache only | Frontier-only only | Both (production) |
| --- | ---: | ---: | ---: | ---: |
| cold, 277 compilations | 0.546 | 0.395 | 0.490 | 0.341 |
| repeat, 27,700 compilations | 54.96 | 41.38 | 49.40 | 36.11 |

Speedup relative to neither optimization:

| Workload | Cache only | Frontier-only only | Both |
| --- | ---: | ---: | ---: |
| cold | 1.38× | 1.11× | 1.60× (37.5% less time) |
| repeat | 1.33× | 1.11× | 1.52× (34.3% less time) |

Reading the results:

- **The cache helps even when no input is compiled twice.** In the cold pass, 105 different programs import the same stdlib modules, so parsed modules and specializations are shared across inputs. The repeated workload adds little beyond that (1.33× vs 1.38×), so the cache gain is not an artifact of recompiling identical inputs.
- **Frontier-only specialization is a smaller, independent gain** (about 1.11× in both workloads). Most inputs need few specialization rounds, so re-checking earlier rounds costs relatively little on this corpus.
- **The effects are close to additive.** On the repeated workload the cache alone saves 13.6s and frontier-only alone saves 5.6s; together they save 18.8s.
- **Selective admission is not measured separately.** It is part of the cache switch.

### Single compile

The `single` workload was added after the run above, so its numbers come from a later run on the same machine with the same settings, committed as [`bench/results/2026-12-24-apple-m4.txt`](../bench/results/2026-12-24-apple-m4.txt):

| Workload | Neither | Cache only | Frontier-only only | Both (production) |
| --- | ---: | ---: | ---: | ---: |
| single, 277 compilations | 0.550 | 0.566 | 0.492 | 0.527 |
| speedup | 1.00× | 0.97× | 1.12× | 1.04× |

- **A one-file compile gets nothing from the cache.** It starts empty, so filling it is pure overhead (about 3%). Frontier-only specialization still saves its 1.12×, so the production configuration nets 1.04×.
- **The cache gains above come from sharing work across programs in one process.** That is the shape of planned batch compilation, not of today's one-file CLI.
- **In the same run, `cold` and `repeat` measured 1.50× and 1.53×** with both optimizations, against 1.60× and 1.52× in the earlier run. The tables above are from the earlier run.

## Limitations

- Cache gains need many programs compiled in one process; a single `noria build` sees 1.04× (see [Single compile](#single-compile)).
- Front-end only, as listed above; LLVM backend and linking time are excluded and would dilute these ratios in an end-to-end build.
- One machine, one corpus. The corpus is a regression suite of small programs, not a sample of real-world code.
- The "frontier-only off" configuration is a reconstruction of the old cost model, not the historical implementation.
- No performance thresholds are enforced in CI.

## Historical measurement (not reproducible)

An earlier experiment, run before this harness existed, compiled 196 inputs for 100 rounds (19,600 compilations) through LLVM IR generation and recorded 27.69s before caching, 20.15s with the first cache, and 7.05s after selective admission and frontier-only specialization. That harness, its input set, and the pre-optimization code were never committed, so the numbers cannot be reproduced or attributed per optimization. They are superseded by the results above and should not be cited.

## What changed

### Parsed module and specialization reuse

[`CompilerCache`](../include/noria/CompilerCache.hpp) owns two mutex-protected LFU caches:

| Cache | Capacity | Admission |
| --- | ---: | --- |
| Parsed stdlib modules | 64 entries | Every parsed stdlib module |
| Stdlib function/struct specializations | 256 entries | Functions with at least 1 KiB computed AST weight; structs with at least eight fields |

Cache keys include the canonicalized stdlib root, module origin, specialization kind, and deterministic mangled name as applicable. This prevents two stdlib roots or two concrete specializations from sharing an entry accidentally.

ASTs are cloned both when stored and retrieved. The extra copying is deliberate: return inference and specialization rewriting mutate the working AST, so returning a shared cached object would make later compilations depend on earlier ones. [`compiler_cache_test.cpp`](../tests/compiler_cache_test.cpp) mutates a retrieved clone and confirms the retained entry remains unchanged.

The cache assumes files under a canonical stdlib root do not change during the process lifetime. [`CompilerCache::clear()`](../include/noria/CompilerCache.hpp) provides explicit invalidation; a long-running compiler service would need content hashes or file metadata in its keys.

### LFU policy and data structures

[`LFUCache`](../include/noria/LfuCache.hpp) groups entries into frequency buckets and keeps direct indexes from keys and frequencies to list nodes. Within the minimum-frequency bucket it evicts the oldest entry, making ties deterministic. Both indexes use Noria's own open-addressed [`HashTable`](../include/noria/HashTable.hpp), which uses double hashing and tombstones.

LFU was chosen because frequently reused stdlib components should survive one-off specializations. Capacity bounds prevent a long-lived process from retaining every concrete instantiation. Admission is part of the policy: a new entry starts at frequency 1 and can only displace the oldest frequency-1 entry. When the cache is full and every resident has been read at least once, the new entry is not admitted and `put` returns `false`. [`lfu_cache_test.cpp`](../tests/lfu_cache_test.cpp) covers promotion, rejected `getIf` reads that do not promote, the admission rule, tie-breaking, capacity churn, duplicate admission, disabled capacity, and index reuse after `clear()`.

### Frontier-only generic work

Monomorphization is a worklist, not a whole-module retry loop. Each round sorts and deduplicates pending requests, emits only unseen concrete functions/structs, type-checks the newly emitted frontier, and discovers requests reachable from that frontier. Generic templates are stripped only after the worklist closes.

This changes the scaling variable from "all specializations emitted so far × number of rounds" toward "new specializations in this round." Deterministic sorting and mangling also make cache keys stable and emitted IR reproducible. Cycle links plus round/expansion limits bound pathological generic growth.