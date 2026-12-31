set shell := ["bash", "-cu"]
# Recipe arguments also arrive as "$@", so `*args` can be forwarded without re-splitting.
set positional-arguments

llvm_bin := env_var_or_default("LLVM_BIN", "")
build_dir := env_var_or_default("BUILD_DIR", "build")
sanitize_build_dir := env_var_or_default("SANITIZE_BUILD_DIR", "build-sanitize")
fuzz_build_dir := env_var_or_default("FUZZ_BUILD_DIR", "build-fuzz")
cmake_flags := env_var_or_default("NORIA_CMAKE_FLAGS", "")
noria := build_dir + "/noria"

default:
    @just --list

configure:
    cmake -S . -B {{build_dir}} {{cmake_flags}}

build: configure
    cmake --build {{build_dir}}

test: build
    ctest --test-dir {{build_dir}} --output-on-failure

sanitize:
    cmake -S . -B {{sanitize_build_dir}} -DNORIA_ENABLE_SANITIZERS=ON {{cmake_flags}}
    cmake --build {{sanitize_build_dir}}
    ctest --test-dir {{sanitize_build_dir}} --output-on-failure

leak: build
    NORIA_RUN_LEAK_CHECKS=1 NORIA_REQUIRE_LEAK_CHECKS=1 ctest --test-dir {{build_dir}} --output-on-failure -L e2e

valgrind: build
    command -v valgrind >/dev/null
    NORIA_PREFIX="valgrind --leak-check=full --error-exitcode=1" ctest --test-dir {{build_dir}} --output-on-failure

full: test sanitize leak

# Fuzz the compiler with libFuzzer (docs/ENGINEERING.md, "Fuzzing"). `just fuzz 60` runs for
# 60 seconds instead of the default in tests/fuzz/compile_fuzzer.options.
# Needs an LLVM clang: on macOS set LLVM_BIN to a Homebrew LLVM's bin directory.
fuzz seconds="":
    FUZZ_BUILD_DIR={{fuzz_build_dir}} LLVM_BIN={{llvm_bin}} tests/fuzz/fuzz.sh build
    FUZZ_BUILD_DIR={{fuzz_build_dir}} tests/fuzz/fuzz.sh run {{seconds}}

# Like `just fuzz`, but every input that compiles also has its IR checked by `opt`. Slower.
# Needs LLVM_BIN (or opt on PATH) when the fuzzer is first configured.
fuzz-ir seconds="":
    FUZZ_TARGET=ir FUZZ_BUILD_DIR={{fuzz_build_dir}} LLVM_BIN={{llvm_bin}} tests/fuzz/fuzz.sh build
    FUZZ_TARGET=ir FUZZ_BUILD_DIR={{fuzz_build_dir}} tests/fuzz/fuzz.sh run {{seconds}}

# Build the fuzzer and run every checked-in fuzz input once (seeds and regression inputs),
# with no mutation. CI runs this.
fuzz-replay:
    FUZZ_BUILD_DIR={{fuzz_build_dir}} LLVM_BIN={{llvm_bin}} tests/fuzz/fuzz.sh build
    FUZZ_BUILD_DIR={{fuzz_build_dir}} tests/fuzz/fuzz.sh replay

ctest: build
    ctest --test-dir {{build_dir}} --output-on-failure

# Both benchmark suites with one combined summary (build-bench/summary.md); CI runs this.
# Arguments go to the runtime suite, e.g. `just bench --profile all --only sieve`.
# FRONTEND_ROUNDS / FRONTEND_TRIALS size the compiler-speed part (defaults 20 / 3).
bench *args:
    mkdir -p build-bench
    just bench-frontend "${FRONTEND_ROUNDS:-20}" "${FRONTEND_TRIALS:-3}" | tee build-bench/frontend.txt
    just bench-runtime "$@"
    { echo "# Benchmarks"; echo; echo "## Compiler front-end speed"; echo; cat build-bench/frontend.txt; echo; cat build-bench/runtime/summary.md; } > build-bench/summary.md
    @echo "combined summary: build-bench/summary.md"

# Front-end (compiler speed) benchmark for docs/PERFORMANCE.md (Release build in its own directory).
bench-frontend rounds="100" trials="5" inputs="examples/basic":
    cmake -S . -B build-bench -DCMAKE_BUILD_TYPE=Release
    cmake --build build-bench --target noria_bench
    build-bench/noria_bench --inputs {{inputs}} --stdlib stdlib --rounds {{rounds}} --trials {{trials}} --csv build-bench/bench.csv

# Runtime benchmarks: benchmarks/ in Noria, C++ and Rust (docs/BENCHMARKS.md).
# Examples: `just bench-runtime --profile all`, `just bench-runtime --only sieve --size large`.
bench-runtime *args:
    cmake -S . -B build-bench -DCMAKE_BUILD_TYPE=Release
    cmake --build build-bench --target noria
    NORIA="${NORIA:-build-bench/noria}" python3 scripts/bench/run.py "$@"

# Unit tests for the benchmark harness itself.
bench-selftest:
    python3 -m unittest discover -s scripts/bench

tokens file="examples/basic/lexer_smoke.noria": build
    {{noria}} --emit-tokens {{file}}

ast file="examples/basic/factorial.noria": build
    {{noria}} --emit-ast {{file}}

ir file="examples/basic/factorial.noria" output="build/out.ll" opt="-O0": build
    {{noria}} {{opt}} {{file}} -o {{output}}

native file="examples/basic/factorial.noria" output="build/out" opt="-O2": build
    {{noria}} build {{opt}} {{file}} -o {{output}}

run file="examples/basic/factorial.noria" output="build/out" opt="-O2": build
    {{noria}} build {{opt}} {{file}} -o {{output}}
    rc=0; {{output}} || rc=$?; echo "exit code: ${rc}"

manual-native file="examples/basic/factorial.noria" output="build/out" opt="-O0": build
    {{noria}} {{opt}} {{file}} -o {{output}}.ll
    if [[ -n "{{llvm_bin}}" ]]; then llc="{{llvm_bin}}/llc"; else llc="$(command -v llc)"; fi; "${llc}" -filetype=obj {{output}}.ll -o {{output}}.o
    clang {{output}}.o -o {{output}}

format:
    if [[ -n "{{llvm_bin}}" ]]; then clang_format="{{llvm_bin}}/clang-format"; else clang_format="$(command -v clang-format)"; fi; "${clang_format}" -i include/noria/*.hpp src/*.cpp

help:
    @echo "Common recipes:"
    @echo "  just build"
    @echo "  just test"
    @echo "  just sanitize"
    @echo "  just leak"
    @echo "  just full"
    @echo "  just valgrind"
    @echo "  just fuzz             # libFuzzer on the compiler; just fuzz 60 for a 60 s run"
    @echo "  just fuzz-ir          # the same, and check the emitted IR with opt (slower)"
    @echo "  just fuzz-replay      # run the checked-in fuzz inputs once"
    @echo "  just bench            # compiler-speed + runtime suites, combined summary"
    @echo "  just bench-frontend   # compiler speed only (rounds=100 trials=5)"
    @echo "  just bench-runtime    # Noria vs C++ vs Rust run time (--profile all, --only, --size)"
    @echo "  just tokens examples/basic/lexer_smoke.noria"
    @echo "  just ast examples/basic/factorial.noria"
    @echo "  just ir examples/basic/factorial.noria build/factorial.ll -O2"
    @echo "  just native examples/basic/factorial.noria build/factorial -O2"
    @echo "  just run examples/basic/factorial.noria build/factorial -O2"

ir-check: build
    BUILD_DIR={{build_dir}} tests/ir_baseline.sh

ir-baseline: build
    BUILD_DIR={{build_dir}} tests/ir_baseline.sh --update
