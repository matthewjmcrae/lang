#!/usr/bin/env bash
# Builds and runs the libFuzzer target in tests/fuzz/compile_fuzzer.cpp.
#
# Usage:
#   tests/fuzz/fuzz.sh build            configure and build the fuzzer in FUZZ_BUILD_DIR
#   tests/fuzz/fuzz.sh run [seconds]    fuzz; seconds overrides max_total_time
#   tests/fuzz/fuzz.sh replay           run every checked-in input once, with no mutation
#
# Limits come from tests/fuzz/compile_fuzzer.options, the only place they are written.
#
# Environment:
#   FUZZ_BUILD_DIR     build directory (default build-fuzz)
#   LLVM_BIN           directory holding an LLVM clang++ with libFuzzer. Needed on macOS,
#                      where Apple clang ships no libFuzzer.
#   SDKROOT            macOS only: SDK to build against (default `xcrun --show-sdk-path`).
#                      An older Homebrew LLVM may need an older SDK than the default.
#   NORIA_CMAKE_FLAGS  extra cmake configure flags, as in the Justfile
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
FUZZ_BUILD_DIR="${FUZZ_BUILD_DIR:-build-fuzz}"
if [[ "${FUZZ_BUILD_DIR}" != /* ]]; then
  FUZZ_BUILD_DIR="${ROOT_DIR}/${FUZZ_BUILD_DIR}"
fi
FUZZER="${FUZZ_BUILD_DIR}/noria_compile_fuzzer"
OPTIONS_FILE="${ROOT_DIR}/tests/fuzz/compile_fuzzer.options"
SEED_DIR="${ROOT_DIR}/tests/fuzz/corpus"
WORK_CORPUS_DIR="${FUZZ_BUILD_DIR}/corpus"
CRASH_DIR="${FUZZ_BUILD_DIR}/crashes"

usage() {
  echo "usage: $0 build | run [seconds] | replay" >&2
  exit 2
}

# Prints one `-name=value` flag per `name = value` line of the options file.
limit_flags() {
  sed -n -E 's/^([a-z_]+)[[:space:]]*=[[:space:]]*([^[:space:]]+)[[:space:]]*$/-\1=\2/p' \
    "${OPTIONS_FILE}"
}

require_fuzzer() {
  [[ -x "${FUZZER}" ]] || {
    echo "fuzz: ${FUZZER} not found; run '$0 build' first or set FUZZ_BUILD_DIR" >&2
    exit 2
  }
}

build() {
  local compiler="clang++"
  if [[ -n "${LLVM_BIN:-}" && -x "${LLVM_BIN}/clang++" ]]; then
    compiler="${LLVM_BIN}/clang++"
  fi

  local -a configure_flags=(-DNORIA_BUILD_FUZZER=ON "-DCMAKE_CXX_COMPILER=${compiler}")
  if [[ "$(uname -s)" == "Darwin" ]]; then
    # A non-Apple clang does not find the SDK's libc++ unless the linker is given its path.
    local sdk="${SDKROOT:-$(xcrun --show-sdk-path)}"
    configure_flags+=("-DCMAKE_OSX_SYSROOT=${sdk}" "-DCMAKE_EXE_LINKER_FLAGS=-L${sdk}/usr/lib")
  fi

  # NORIA_CMAKE_FLAGS is a space-separated flag list, as in the Justfile.
  # shellcheck disable=SC2086
  cmake -S "${ROOT_DIR}" -B "${FUZZ_BUILD_DIR}" "${configure_flags[@]}" ${NORIA_CMAKE_FLAGS:-}
  cmake --build "${FUZZ_BUILD_DIR}" --target noria_compile_fuzzer --parallel
}

run() {
  require_fuzzer
  local -a flags=()
  local flag
  while IFS= read -r flag; do flags+=("${flag}"); done < <(limit_flags)
  if [[ -n "${1:-}" ]]; then
    [[ "$1" =~ ^[0-9]+$ ]] || usage
    # A later flag overrides an earlier one.
    flags+=("-max_total_time=$1")
  fi

  mkdir -p "${WORK_CORPUS_DIR}" "${CRASH_DIR}"
  # libFuzzer writes new inputs to the first directory and only reads the second.
  "${FUZZER}" "${flags[@]}" "-artifact_prefix=${CRASH_DIR}/" "${WORK_CORPUS_DIR}" "${SEED_DIR}"
}

replay() {
  require_fuzzer
  local -a flags=()
  local flag
  while IFS= read -r flag; do flags+=("${flag}"); done < <(limit_flags)
  mkdir -p "${CRASH_DIR}"
  "${FUZZER}" "${flags[@]}" "-artifact_prefix=${CRASH_DIR}/" -runs=0 "${SEED_DIR}"
}

case "${1:-}" in
  build)
    [[ $# -eq 1 ]] || usage
    build
    ;;
  run)
    [[ $# -le 2 ]] || usage
    run "${2:-}"
    ;;
  replay)
    [[ $# -eq 1 ]] || usage
    replay
    ;;
  *) usage ;;
esac
