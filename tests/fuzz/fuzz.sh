#!/usr/bin/env bash
# Builds and runs the libFuzzer targets in tests/fuzz/compile_fuzzer.cpp.
#
# Usage:
#   tests/fuzz/fuzz.sh build            configure and build the fuzzer in FUZZ_BUILD_DIR
#   tests/fuzz/fuzz.sh seed             add the example programs to the working corpus,
#                                       creating it if needed
#   tests/fuzz/fuzz.sh run [seconds]    fuzz; seconds overrides max_total_time. Seeds first
#                                       if there is no working corpus yet
#   tests/fuzz/fuzz.sh trim             drop working-corpus inputs that reach no code the
#                                       others miss
#   tests/fuzz/fuzz.sh replay           run every checked-in input once, with no mutation
#   tests/fuzz/fuzz.sh minimize <file>  shrink a crash input for 60 seconds; the smaller
#                                       inputs are written next to the other findings
#
# Limits come from tests/fuzz/compile_fuzzer.options, the only place they are written.
#
# Environment:
#   FUZZ_TARGET        which target: `compile` (default) stops at IR; `ir` also checks the
#                      IR with opt, is slower, and keeps its own corpus and crash folders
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
FUZZ_TARGET="${FUZZ_TARGET:-compile}"
case "${FUZZ_TARGET}" in
  compile) target_suffix="" ;;
  ir) target_suffix="-ir" ;;
  *)
    echo "fuzz: FUZZ_TARGET must be 'compile' or 'ir', not '${FUZZ_TARGET}'" >&2
    exit 2
    ;;
esac
FUZZER_NAME="noria_${FUZZ_TARGET}_fuzzer"
FUZZER="${FUZZ_BUILD_DIR}/${FUZZER_NAME}"
OPTIONS_FILE="${ROOT_DIR}/tests/fuzz/compile_fuzzer.options"
DICTIONARY="${ROOT_DIR}/tests/fuzz/noria.dict"
SEED_DIR="${ROOT_DIR}/tests/fuzz/corpus"
REGRESSION_DIR="${ROOT_DIR}/tests/fuzz/regressions"
WORK_CORPUS_DIR="${FUZZ_BUILD_DIR}/corpus${target_suffix}"
CRASH_DIR="${FUZZ_BUILD_DIR}/crashes${target_suffix}"

usage() {
  echo "usage: $0 build | seed | run [seconds] | trim | replay | minimize <file>" >&2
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
  cmake --build "${FUZZ_BUILD_DIR}" --target "${FUZZER_NAME}" --parallel
}

# Fills `flags` with the limits. A first argument of `no-time-limit` leaves out
# max_total_time, for steps that must run to completion.
flags=()
load_flags() {
  flags=()
  local flag
  while IFS= read -r flag; do
    if [[ "${1:-}" == "no-time-limit" && "${flag}" == -max_total_time=* ]]; then
      continue
    fi
    flags+=("${flag}")
  done < <(limit_flags)
}

# Copies the example programs and the checked-in seeds to a temporary directory, then lets
# libFuzzer add to the working corpus only those that reach code it does not reach yet.
# Inputs already in the working corpus stay, so a corpus restored from a cache keeps what
# earlier runs found and still picks up new examples. Nothing is copied into the repo.
seed() {
  require_fuzzer
  local staging
  staging="$(mktemp -d)"
  # shellcheck disable=SC2064
  trap "rm -rf '${staging}'" EXIT

  local group file
  for group in basic invalid invalid_syntax; do
    for file in "${ROOT_DIR}/examples/${group}"/*.noria; do
      # The three folders reuse some file names.
      cp "${file}" "${staging}/${group}_$(basename "${file}")"
    done
  done
  cp "${SEED_DIR}"/* "${staging}/"

  load_flags no-time-limit
  mkdir -p "${WORK_CORPUS_DIR}" "${CRASH_DIR}"
  # A merge skips an input that fails and saves it with the other findings.
  "${FUZZER}" "${flags[@]}" "-artifact_prefix=${CRASH_DIR}/" -merge=1 "${WORK_CORPUS_DIR}" \
    "${staging}"
}

run() {
  require_fuzzer
  if [[ -n "${1:-}" ]]; then
    [[ "$1" =~ ^[0-9]+$ ]] || usage
  fi
  if [[ ! -d "${WORK_CORPUS_DIR}" || -z "$(ls -A "${WORK_CORPUS_DIR}")" ]]; then
    seed
  fi

  load_flags
  if [[ -n "${1:-}" ]]; then
    # A later flag overrides an earlier one.
    flags+=("-max_total_time=$1")
  fi

  mkdir -p "${CRASH_DIR}"
  "${FUZZER}" "${flags[@]}" "-dict=${DICTIONARY}" "-artifact_prefix=${CRASH_DIR}/" \
    "${WORK_CORPUS_DIR}"
}

# Rewrites the working corpus as the smallest set of its inputs that reaches the same code.
# The old corpus is replaced only after the merge succeeds.
trim() {
  require_fuzzer
  [[ -d "${WORK_CORPUS_DIR}" ]] || {
    echo "fuzz: no working corpus at ${WORK_CORPUS_DIR}; run '$0 seed' first" >&2
    exit 2
  }
  local trimmed="${WORK_CORPUS_DIR}.trimmed"
  rm -rf "${trimmed}"
  mkdir -p "${trimmed}"

  load_flags no-time-limit
  mkdir -p "${CRASH_DIR}"
  "${FUZZER}" "${flags[@]}" "-artifact_prefix=${CRASH_DIR}/" -merge=1 "${trimmed}" \
    "${WORK_CORPUS_DIR}"
  rm -rf "${WORK_CORPUS_DIR}"
  mv "${trimmed}" "${WORK_CORPUS_DIR}"
}

replay() {
  require_fuzzer
  load_flags no-time-limit
  mkdir -p "${CRASH_DIR}"
  "${FUZZER}" "${flags[@]}" "-artifact_prefix=${CRASH_DIR}/" -runs=0 "${SEED_DIR}" \
    "${REGRESSION_DIR}"
}

minimize() {
  require_fuzzer
  [[ -f "$1" ]] || {
    echo "fuzz: no such crash input: $1" >&2
    exit 2
  }
  load_flags no-time-limit
  mkdir -p "${CRASH_DIR}"
  "${FUZZER}" "${flags[@]}" "-artifact_prefix=${CRASH_DIR}/" -minimize_crash=1 \
    -max_total_time=60 "$1"
}

case "${1:-}" in
  build)
    [[ $# -eq 1 ]] || usage
    build
    ;;
  seed)
    [[ $# -eq 1 ]] || usage
    seed
    ;;
  run)
    [[ $# -le 2 ]] || usage
    run "${2:-}"
    ;;
  trim)
    [[ $# -eq 1 ]] || usage
    trim
    ;;
  replay)
    [[ $# -eq 1 ]] || usage
    replay
    ;;
  minimize)
    [[ $# -eq 2 ]] || usage
    minimize "$2"
    ;;
  *) usage ;;
esac
