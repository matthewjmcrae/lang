# Runtime benchmarks: Noria vs C++ vs Rust

The programs in [`benchmarks/`](../benchmarks/) each exist in Noria, idiomatic C++ and idiomatic Rust. The suite compiles all three, checks that they print the same output, and times them on the same machine. Use it to find where Noria's generated code falls behind and to measure whether a compiler change helps. Compiler speed is measured separately, in [PERFORMANCE.md](PERFORMANCE.md).

Covers issues #33 (runtime comparison) and #32 (benchmarks in CI).

## Running it

```sh
just bench-runtime                              # all benchmarks, release profile, default size
just bench-runtime --only sieve,nbody           # a subset
just bench-runtime --tags containers            # by tag
just bench-runtime --profile all                # every optimization level (O0, O1, O2, O3)
just bench-runtime --size small,default,large   # size tiers
just bench-runtime --noria before=../old/build-bench/noria --noria after=build-bench/noria
just bench-runtime --compare old/results.json   # before/after against an earlier run
just bench-runtime --list                       # what is available
just bench                                      # this suite + the compiler-speed suite, one summary
```

`just bench-runtime` builds the compiler in Release mode in `build-bench/`, then runs [`scripts/bench/run.py`](../scripts/bench/run.py). Run `scripts/bench/run.py --help` for every option. Results go to `build-bench/runtime/`:

| File | Contents |
| --- | --- |
| `summary.md` | Tables per profile: mean (min–max) per language, plus Noria/C++ and Noria/Rust ratios |
| `results.json` | Raw samples, statistics, exact compiler versions, flags, host and commit (versioned schema) |
| `results.csv` | One row per timed run, for spreadsheets |
| `compare.md` | Before/after table, with `--compare` |

Locally you need `clang++` and `rustc` on `PATH` (or set `CXX` / `RUSTC`). `--skip-missing` runs without a missing language. Local numbers are fine for quick before/after checks on one machine. Numbers you quote should come from CI.

## Method

**Same work in every language.** Each program implements one algorithm in all three languages, with the same input data and the same printed checksum. Input data comes from one 32-bit linear congruential generator (`state = state * 1103515245 + 12345`, value = bits 16–30). Noria has no command-line arguments, stdin or clock yet, so the problem size is compiled into each binary:
- Noria gets a generated `[[allvalid]] fn bench_size() -> i32`.
- C++ gets a generated `bench_size.h`.
- Rust gets `include!(concat!(env!("OUT_DIR"), "/bench_size.rs"))`.

**Idiomatic, not identical.** Each version uses what a developer in that language would normally reach for: `std::vector`, `std::unordered_map`, `std::map` and `std::priority_queue` in C++; `Vec`, `HashMap`, `BTreeMap` and `BinaryHeap` in Rust; Noria's `Sequence`, `Dictionary` and `std::heap`. Where a language forces a different design (Noria cannot store structs in a `Sequence`, so `nbody` uses one sequence per field), the benchmark's `notes` say so. [`benchmarks/README.md`](../benchmarks/README.md) lists every such difference.

**Correctness first.** Every run's output, warm-ups included, must match the checked-in `expected*.txt` for that size and must match the other languages. A mismatch, crash or failed build makes the run exit non-zero.

**Flags.** Profiles live in [`scripts/bench/profiles.json`](../scripts/bench/profiles.json):

| Profile | Noria | C++ (clang++) | Rust (rustc) |
| --- | --- | --- | --- |
| `release` (default) | `-O2` | `-O2` | `-C opt-level=3` (what `cargo --release` uses) |
| `O0` … `O3` | `-O<n>` | `-O<n>` | `-C opt-level=<n>` |

On top of those, every profile also passes:
- C++: `-std=c++20 -ffp-contract=off`. Without contraction off, clang fuses `a*b+c` into FMA instructions on arm64. Noria and Rust don't, so float results would differ.
- Rust: `--edition 2021 -C debug-assertions=off -C overflow-checks=off -C codegen-units=16`, so the O-levels differ only in optimization.

C++ uses clang so that all three languages share an LLVM backend.

**Timing.**
- Every binary gets 1 untimed warm-up run, then 3 timed runs. The warm-up absorbs one-time costs such as the OS scanning a newly built binary.
- Within each round the run order is shuffled (fixed seed), so a slow moment on a shared VM is spread across languages.
- Wall time is measured around the process. User/system CPU time and peak memory come from `wait4` for that one process.
- Reports show the mean with the min–max range. `--runs` and `--warmup` change the counts.

**Sizes.** Each benchmark has `small` (seconds of total work, for smoke tests), `default` (CI; C++ takes roughly 0.1–1 s) and `large`. Results under 20 ms are marked `‡`: at that point process start-up dominates, or the compiler may have folded the work away.

## Reading the results

- **Noria ÷ C++, Noria ÷ Rust:** Noria's mean divided by the other language's mean at the same profile. 1.00× is parity; above 1 means Noria is slower. These ratios are the numbers to track when optimizing.
- **`†` (opt-level mismatch):** `noria build -O<n>` runs `opt -O<n>` but calls `llc` without a level, so code generation is always `-O2`. Noria's `O0`, `O1` and `O3` columns are therefore not like-for-like with C++ and Rust at those profiles. The marker goes away once the driver forwards the level to `llc`: update `CODEGEN_FOLLOWS_OPT_LEVEL` in [`scripts/bench/languages/noria.py`](../scripts/bench/languages/noria.py).
- **`~noise (+x%)`:** in before/after columns, the two min–max ranges overlap, or the change is under 3%. Either way it can't be told apart from noise. Changes in **bold** are outside both ranges and at least 3%. The 3% floor comes from a check that timed one compiler under two labels with 3 runs each: on an idle Apple M4, identical binaries differed by up to 6% (mean 2%), and once the ranges did not overlap. Hosted CI runners are noisier: in the first CI run, bst_map's two identical binaries came out 8% apart with non-overlapping ranges. To resolve smaller changes, raise `--runs`.
- **`same binary: noise (+x%)`:** both compilers produced byte-identical executables (the harness records each binary's SHA-256), so the change cannot be real. These rows also show how noisy the runner was during that job.
- **Known failures:** runs a manifest lists under `known_failures` are reported but do not fail the run. When one starts passing, the report says so; delete that entry.
- **Peak memory and binary size:** in the collapsible section under each table. On Linux a child's peak memory includes what it inherited from the Python harness before `exec` (about 18 MiB in the CI container), so no program can report less. The harness measures that floor with a trivial program and shows values at it as `≤ floor`.

## In CI

[`.github/workflows/bench.yml`](../.github/workflows/bench.yml) runs `just bench` (this suite plus the compiler-speed suite) in the container from [`ci/bench.Dockerfile`](../ci/bench.Dockerfile), on GitHub's `ubuntu-24.04` runners.

| Trigger | What runs |
| --- | --- |
| Push to `main` | `release` profile, `default` size; results in the job summary and an artifact kept 90 days |
| Pull request labelled `perf` | Same, plus a **before/after** column: the PR's compiler and the base branch's compiler are built and timed side by side in the same job |
| Manual (**Actions → Benchmarks → Run workflow**) | Choose profiles (e.g. `all`), sizes, benchmarks and the number of runs |

Slowdowns never fail the job, because shared runners are too noisy to gate on. Wrong output or a failed build does. Every PR also runs the harness's own unit tests (`just bench-selftest`) in the regular CI workflow.

**Pinned environment.** The image pins:
- Ubuntu 24.04 by digest.
- LLVM/clang to major version 18 (Ubuntu's 18.1.x; Noria's backend and the C++ compiler both use it).
- Rust to an exact version (`RUST_VERSION`).

`results.json` records the exact versions of every run. Change a pinned version only on purpose and say so in the PR, because absolute times change with it. Ratios are the stable signal.

**Noise.** GitHub's hosted runners are shared VMs. Expect a few percent of variation between runs, and more for very short benchmarks. In a before/after run, C++ and Rust timings are shared by both compilers, so the change in the Noria columns is the signal. When comparing separate runs (`--compare`), the C++ and Rust rows show how much the machine itself drifted; treat Noria changes smaller than that as noise.

## Adding things

**A benchmark.** Create `benchmarks/<name>/` with:
- `main.noria`, `main.cpp` and `main.rs`, which read the size from `bench_size()` / `BENCH_SIZE` and print a checksum.
- A `bench.json` manifest. The schema is in [`scripts/bench/manifest.py`](../scripts/bench/manifest.py); copy an existing one.

Then run:

```sh
just bench-runtime --only <name> --size small,default,large --write-expected
```

`--write-expected` creates missing `expected*.txt` files, but only when at least two languages printed the same output and nothing failed. Commit those files. The runner discovers the folder automatically; nothing else changes.

**A language or compiler.** Add a module in [`scripts/bench/languages/`](../scripts/bench/languages/) that defines `ADAPTER`: how to find the compiler, inject the size, build and run. Then add its flags to every profile in `profiles.json`. `just bench-selftest` checks that every profile covers every language. To compare two compilers for the same language (two Noria builds, or clang vs g++), use `--compiler LANG:LABEL=PATH` twice.

**A profile.** Add an entry to `profiles.json`, e.g. `O3-lto` or `native` with `-march=native`. Groups (`all`) are lists of profiles.

**When Noria gains features.** The harness is written so today's language limits are configuration, not code:
- Command-line arguments or stdin: set a manifest's `input` to `args` or `stdin`. One binary then serves every size, and the size arrives at run time, so compilers can no longer fold it as a constant.
- A clock: set `timing` to `internal` and print `BENCH_NS=<n>`. Only the timed kernel is measured, without process start-up.
- New types or syntax (`i64`, `break`, structs in sequences): list them in the Noria adapter's `features`, then write benchmarks with `"requires": {"noria": ["i64"]}`. Benchmarks whose requirements aren't met are skipped, not failed.
- User modules: a manifest can list several source files per language.

## Known issues found by the suite

- **Stack growth from `let` inside loops.** The compiler emits a local's `alloca` where it is declared, not in the entry block. A loop with a `let` in its body therefore grows the stack every iteration, by at least 16 bytes on arm64.
  - At `-O0` this crashes 6 of the 10 benchmarks at their default sizes: in the benchmarks' own loops, and in stdlib loops such as the per-element `Sequence` drop.
  - At `-O2` most slots are optimized away, but `hashmap_rehash` keeps two, so a `Dictionary<_, _, hashmap>` crashes at 393,217 entries.
  - Filed as [#62](https://github.com/matthewjmcrae/lang/issues/62) and tracked as `known_failures` in the affected manifests.
- **`noria build` does not pass `-O<n>` to `llc`** (see `†` above).

## Results

No results are published here yet. Per the roadmap, the numbers in this section come only from CI runs on `main`. Copy them from the latest run's job summary, and link the run.

## Limitations

- Ten small programs are not a representative workload. Each one isolates a kind of work so a regression or a win can be attributed.
- Sizes are compile-time constants (see above), which helps all three compilers equally but may let them specialize code in ways a real program wouldn't allow.
- Hosted runners vary from run to run. Before/after comparisons in one job are much more reliable than comparisons across runs.
- Library quality is part of the result: `std::map` vs `BTreeMap` vs Noria's BST, or SipHash vs `std::hash`, is a real difference that users of each language get. Where the goal is to compare code generation for the same algorithm (`sort_quicksort`), all three versions implement it by hand.
