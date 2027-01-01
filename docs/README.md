# Noria

Noria is a statically typed compiled language created by Matthew McRae. Its C++20 compiler owns the pipeline from source text to LLVM IR, and its standard library is written largely in Noria itself. The CLI can emit inspectable textual LLVM IR or drive LLVM object emission and host linking to produce native executables on macOS, Linux and x86-64 Windows.

This repository is deliberately scoped as a focused language implementation rather than a production ecosystem. Within that scope it tackles the parts that make compiler work interesting: type and return inference, source modules, generic specialization, representation-independent data structures, ownership-aware code generation, deterministic diagnostics, runtime safety checks, and cross-platform validation.

# Noria V2.5
Noria V2.5 is currently in active development. Behaviourally identical to Noria V2, but with improved code cleanliness, bugfixes, and CI infrastructure, including a perf harness that benchmarks Noria programs against identical programs in C++ and Rust, which will be used for implementing compiler optimizations in Noria V3.

# Noria V3

Noria V3 is currently in active development and will be the biggest update to the language yet. Development time is expected to be ~3-4 months with aim to make a fully functional equivalent to other systems programming languages (C++, Rust)

# Docs

| Document | Use it for |
| --- | --- |
| **This page** | Project scope, current status, build instructions, and a guided code tour |
| [Engineering](ENGINEERING.md) | Pipeline invariants, ownership, runtime layouts, design decisions, and tradeoffs |
| [Performance](PERFORMANCE.md) | Benchmark methodology, optimization attribution, cache design, and measurement limits |
| [Benchmarks](BENCHMARKS.md) | Runtime benchmarks: the same programs in Noria, C++ and Rust, run in CI |
| [Language reference](SYNTAX.md) | Implemented syntax, semantics, standard-library APIs, traps, and limitations |
| [Contributing](../CONTRIBUTING.md) | Commit and merge conventions, including keeping granular history |

## Project Highlights

- **A complete compiler.** The pipeline owns lexing, parsing, AST design, module resolution, semantic analysis, monomorphization, LLVM IR emission, optimization handoff, object emission, native linking, and diagnostics.
- **Language features are backed by architecture.** Canonical types, visitor-based AST passes, shared semantic registries, place/rvalue separation, and a compiler facade keep later features from becoming one-off branches.
- **Generics have real compile-time semantics.** Noria infers type arguments, checks tag-specific constraints, emits only reachable concrete specializations, detects recursive specialization cycles, and gives specializations deterministic names.
- **Managed values have defined ownership behavior.** Strings, arrays, structs containing managed fields, and standard-library ADTs are cloned, borrowed, moved, and dropped explicitly by generated code,without a garbage collector. Default-initialized locals, field and index assignment, collection `+`, and projections of temporaries follow the same unique-ownership rule.
- **Compiler performance work is measured and reproducible.** On the 277 accepted corpus programs, compiled in-process through LLVM IR generation (front end only, no LLVM backend or linking), the process-local LFU cache and frontier-only specialization together cut aggregate time by **1.60×** for one cold pass over the whole corpus in one process and **1.52×** over 100 repeated rounds. A one-file compile starts with an empty cache and gains 1.04×, almost all from frontier-only specialization. On its own, the cache gives 1.38× cold (1.33× repeated) and frontier-only specialization about 1.11×. `just bench-frontend` reproduces the numbers; the [performance case study](PERFORMANCE.md) reports each effect separately and lists the measurement limits.
- **Failure behavior is part of the contract.** The current regression suite compiles 277 accepted programs, rejects 153 semantic failures and 22 lexer/parser failures, runs native exit/stdout/trap checks, and includes 13 focused C++ test executables.
- **Memory safety and resilience get dedicated workflows.** Compiler and generated-code sanitizers, portable leak checks, deterministic container reference models

## Examples

```noria
import std::sequence::{Sequence, sequence_len, sequence_push};

struct Score {
  i32: value; // Type:name and name:Type declarations are both valid.
}

helper sum(values: Sequence<i32>) { // Return type is inferred as i32.
  let i: i32;
  let total: i32; // Defaults to 0.

  while i < sequence_len(values) {
    total = total + values[i];
    i = i + 1;
  }
  return total;
}

fn main() -> i32{
  let values: Sequence<i32>; // Empty Sequence<i32, arr> by default.
  sequence_push(values, 10);
  sequence_push(values, 32);
  return sum(values);
}
```

Several choices are intentionally unusual:

- The public container abstraction is the **ADT name** (`Sequence`, `Dictionary`, or `Set`), not the backing-container name. `arr`, `list`, `bst`, `hashmap`, and `hashset` are compile-time implementation tags: changing a tag changes representation and complexity, not the API.
- The last implementation argument has an ADT-specific default from the shared container registry: `Sequence<T>` uses `arr`; `Dictionary<K, V>` and `Set<T>` use `hashmap` (`hashset` is an alias used for Set).
- Typed declarations can put the name or type first: `value: i32` and `i32: value` are equivalent.
- `fn`, `helper`, `util`, and `recfn` are function declaration keywords that describe the function body in the function header. The compiler enforces them: a `util` is short and loop-free, a `recfn` calls itself, and a `helper` is called by another function.
- A trailing `-> Type` is optional in function declarations when returns provide enough information, but can still be best practice to include to make function headers more descriptive.
- Top-level structs and functions are collected before bodies are checked, so declarations do not need to be ordered around their uses. Imports are the exception: they must come first.

## Language overview

Noria currently includes:

- `i32`, `f64`, `bool`, `str`, `void`, heap allocated arrays `[T]`, structs, and generic structs/functions
- explicit or inferred local types, type/name order-independent declarations, recursive calls, and inferred return types
- arithmetic, comparison, bitwise, short-circuit logical, unary, indexing, field access, and explicit `as` casts
- `if` / `else if` / `else`, `while`, lexical scopes, and explicit returns on all completing paths
- module-private struct fields and selective `import std::<path>::{...}` declarations
- compile-time implementation tags and constraints for generic implementation families
- checked bounds, allocation, integer division/remainder, shift, and float-to-integer conversion failures

Identifiers and keywords are case-insensitive; string contents retain their case. Noria does not perform implicit numeric conversions.

See [SYNTAX.md](SYNTAX.md) for the grammar, precedence, defaults, [ownership rules](SYNTAX.md#ownership), ADT APIs, diagnostics, and limitations.

## Standard library

The standard library demonstrates one stable ADT interface over multiple compile-time-selected implementations. A shared container registry records each ADT's module, canonical name, full type-argument arity, and default implementation tag; ADT defaulting consults that metadata after import resolution.

| Module | Abstraction | Implementations and default         | Representative operations |
| --- | --- |-------------------------------------| --- |
| `std::sequence` | `Sequence<T, I>` | `arr`, `list`; default `arr`        | `push`, `pop`, `get`, `set`, `insert`, `remove`, `[]`, `+` |
| `std::dictionary` | `Dictionary<K, V, I>` | `bst`, `hashmap`; default `hashmap` | `insert`, `contains`, `get`, `get_or`, `remove`, `[]` |
| `std::set` | `Set<T, I>` | `bst`, `hashmap` (`hashset` alias); default `hashmap` | `insert`, `contains`, `remove`, membership `[]` |
| `std::heap` | algorithms over `Sequence<T, I>` | inherits the sequence tag           | `heappush`, `heappop`, `heapify` |

For example, `Sequence<i32, arr>` provides amortized O(1) append and O(1) indexed access, while `Sequence<i32, list>` provides O(1) append but O(n) indexed access. Both expose the same source-level operations. Dictionary and Set follow the same model: an unbalanced BST offers O(h) operations. `hashmap` and `hashset` are open addressed implementations which targets O(1) average lookup and resize at 75% load.

The implementation tags are erased by monomorphization, there is no runtime branch or virtual dispatch to select a representation.

## Compiler architecture

```text
.noria source
    │
    ├─ Lexer ──────────────> tokens + file/line/column locations
    ├─ Parser ─────────────> owned AST with canonical language types
    ├─ ModuleResolver ─────> selective stdlib imports + symbol origins
    ├─ ADT defaulting ─────> registry expands omitted implementation tags
    ├─ TypeChecker ────────> declarations, inference, constraints, places
    ├─ Monomorphizer ──────> reachable, deduplicated specializations
    ├─ LLVMGenerator ──────> ownership-aware textual LLVM IR
    ├─ opt (optional) ─────> LLVM -O1/-O2/-O3 pipeline
    ├─ llc (when found) ───> target object file
    └─ host clang ─────────> final link; can consume IR if llc is unavailable
```

The public `compileSource()` facade can stop after tokens, AST, typed AST, or LLVM IR. The CLI remains responsible for files, options, optimization, and native linking; compiler stages remain usable directly from C++ tests.

## Build and run

Requirements:

- CMake 3.20+
- a C++20 compiler
- host `clang` for the CLI's native-executable mode
- LLVM `opt` for `-O1` through `-O3`
- LLVM `llc` for matched LLVM object emission and the full CI path; native builds fall back to letting host Clang consume IR when `llc` is unavailable
- unoptimized IR emission requires neither LLVM libraries nor external LLVM tools
- optionally `just` for convenience recipes and Valgrind for the Linux leak lane
- on Windows: the MSYS2 CLANG64 environment (see [Windows](#windows))

```bash
cmake -S . -B build
cmake --build build
```

Install the compiler and bundled standard library into a prefix:

```bash
cmake --install build --prefix /usr/local
```

`noria` can then be invoked from `PATH`. It locates `stdlib` next to the executable, at `../stdlib` (in-tree builds), or at `../share/noria/stdlib` (the CMake install layout). Override with `--stdlib <dir>` or `NORIA_STDLIB`.

Emit LLVM IR:

```bash
./build/noria examples/basic/factorial.noria -o build/factorial.ll
```

Build and run a native executable:

```bash
./build/noria build -O2 examples/basic/factorial.noria -o build/factorial
./build/factorial
echo $?
```

Inspect front-end output:

```bash
./build/noria --emit-tokens examples/basic/lexer_smoke.noria
./build/noria --emit-ast examples/basic/factorial.noria
```

### Windows

Noria runs on x86-64 Windows with the MinGW toolchain from [MSYS2](https://www.msys2.org/). Programs target `x86_64-w64-windows-gnu` and link against the Universal C Runtime. Build and test from the **CLANG64** shell after installing the toolchain:

```bash
pacman -S git diffutils mingw-w64-clang-x86_64-{clang,llvm,cmake,ninja,just}
just test
```

Executables get the `.exe` suffix (`a.exe` when `-o` is omitted), and Noria programs print Windows line endings. If you set `LLVM_BIN`, give it in Windows form (`C:/msys64/clang64/bin`), because the compiler is a native Windows program. Configuring links `build/stdlib` to `stdlib/`, and one `just test` case runs noria through a symlink on `PATH`. Windows allows symlinks only with Developer Mode on or from an admin shell. Without either, CMake copies the stdlib instead (re-run it after editing the stdlib), and that `just test` case fails.

Set `LLVM_BIN` to the LLVM tool directory when `opt` and `llc` are not in their default locations. Keeping both tools from the same LLVM installation avoids dialect mismatches between optimized IR and object emission; final linking still uses the host Clang driver so platform SDK and system-library discovery remain native to the host.

## Verification

CTest is the canonical entry point:

```bash
ctest --test-dir build --output-on-failure
```

Or use the repository workflows:

```bash
just test       # build + C++ tests + end-to-end compiler suite (no leak checkers)
just sanitize   # ASan + UBSan for the compiler, plus generated-code ASan on native checks
just leak       # required portable leak checks on the container corpus only
just full       # normal + sanitizer + required leak suites
just valgrind   # wrap compiler invocations under Valgrind
```

| Workflow | What it checks |
| --- | --- |
| `just test` | All 16 CTest entries: the end-to-end corpus, 13 C++ executables, a macOS leak-output classifier test, and a documentation/corpus-count guard |
| `just sanitize` | ASan/UBSan on the compiler and generated-code ASan (Linux and Windows: instrument IR, clang-link; `detect_leaks=1` on Linux only, because Windows has no LSan; Darwin: one-step `-fsanitize=address -c` of original IR, `detect_leaks=0`; Homebrew `opt` IR that Apple clang cannot parse falls back to `llc` without ASan hooks) |
| `just leak` | Container-focused leak fixtures using Valgrind when available, otherwise Linux ASan/LSan or macOS `leaks`; fails if no checker can run, so it is not run on Windows |

The end-to-end harness validates more than successful compilation. It checks located diagnostics, emitted IR patterns, native exit codes and stdout, stable runtime trap status/messages, ownership drops, specialization reuse, and ADT conformance across implementation tags. A named high-risk manifest reruns ownership and container cases at `-O2`. Ubuntu LSan on generated natives (`just sanitize`) is the leak gate for forgotten drops; Darwin generated-code ASan catches use-after-free and overflow, not leaks. Container fixtures cover both Sequence implementations, both Dictionary/Set representations, mixed scalar widths, heap-allocated strings, arrays, and heap-over-Sequence. Four generated-but-checked-in reference models each replay a deterministic 300-operation trace against expected state, including clone divergence, resize/tombstone behavior, and alternate representations.

The harness also exercises `noria --help`, stdlib discovery through `PATH` from another directory, the `cmake --install` layout, and the same-LLVM `llc` object path used before host linking. GitHub Actions requires both `opt` and `llc` and runs normal, sanitizer, and required leak lanes on Ubuntu. The same lanes run on macOS only when the newest commit's message contains `[macos]`, or on a manual run, because macOS runner minutes cost about ten times as much. A separate Windows workflow runs the normal and sanitizer lanes with MSYS2 CLANG64 nightly on `main` and on manual runs; it is not a required check.

See [PERFORMANCE.md](PERFORMANCE.md) for the front-end benchmark (`just bench-frontend`) and [BENCHMARKS.md](BENCHMARKS.md) for the runtime comparison with C++ and Rust (`just bench-runtime`); `just bench` runs both. Performance thresholds are not enforced in CI.

## Current Boundaries

- only bundled `std::` modules can be imported;
- no `for`, `break`, `continue`, globals, user-defined traits, or implicit conversions;
- no additional integer widths or exponent-form float literals;
- implementation tags and constraints are closed compiler concepts rather than a user-extensible trait system;
- containers support scalar elements/keys/values, not arbitrary nested ADTs or struct elements;
- the BST is currently not self-balancing, and the list-backed heap exposes the cost of poor random access;
- the compiler emits textual LLVM IR instead of using LLVM's C++ API.


## AI Workflow

Since this project was deeper in scope than what an AI agent could handle by itself, I viewed this project as an opportunity to learn about how to *work with* AI and effectively integrate AI into my workflow.

I found AI most effective when the problem had already been decomposed into small steps and the architecture was very clear. For prototyping new features, I generally preferred cheaper models (e.g., Composer 2.5) since they are good enough to handle the task when given a clear plan.

AI was especially useful for test-driven development. Before implementing a new feature, I could generate large sets of positive and negative Noria programs describing the intended behaviour, then develop against those tests.

I also used AI to quickly explore unfamiliar technical concepts. While designing Noria’s memory model, for example, I used it to compare garbage collection and C++ style ownership approaches, helping me map out the tradeoffs before choosing a direction.

AI had many limitations as AI implementations were often correct at a high level, but had problems at the systems level. Many AI implementations were inefficient and leaked memory. This is where my architectural decisions became especially important, both in shaping Noria’s memory model and in the performance work on caching and generic specialization.
