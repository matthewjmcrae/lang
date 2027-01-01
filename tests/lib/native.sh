# shellcheck shell=bash
# Linking emitted IR into native executables (optionally with ASan) and running them.
# Sourced by tests/run_examples.sh; relies on its globals.

# Linux needs libm for llvm.sqrt.f64 / llvm.pow.f64; macOS provides them via libSystem.
# When NORIA_NATIVE_ASAN=1, native programs are linked with the ASan runtime.
# Linux: instrument IR with LLVM ASan passes, then clang the instrumented .ll.
# Darwin: one-step compile original IR with Apple clang -fsanitize=address -c.
# Do not compile asan.ll on Darwin (AppleClang 21 rejects a second codegen of
# already-instrumented IR). Homebrew opt IR (target_memN) falls back to llc
# without requiring ASan hooks. Never send Apple-clang IR through Homebrew llc.
strip_llvm_comdat() {
  local input="$1"
  local output="$2"
  awk '
    /^\$/ && /comdat/ { next }
    {
      gsub(/ comdat any/, "")
      gsub(/ comdat/, "")
      print
    }
  ' "${input}" >"${output}"
}

object_has_asan_hooks() {
  local object_file="$1"
  local nm_tool=""
  if command -v nm >/dev/null 2>&1; then
    nm_tool="nm"
  elif [[ -n "${LLVM_BIN}" && -x "${LLVM_BIN}/llvm-nm" ]]; then
    nm_tool="${LLVM_BIN}/llvm-nm"
  elif command -v llvm-nm >/dev/null 2>&1; then
    nm_tool="llvm-nm"
  else
    return 1
  fi
  "${nm_tool}" "${object_file}" 2>/dev/null | grep -Eq '__asan_(init|report_)'
}

link_darwin_asan() {
  local llvm_ir="$1"
  local executable="$2"
  local object_file="${executable}.o"

  # One compilation of the original IR. Never clang -c asan.ll. Keep clang stderr.
  if "${CLANG}" -fsanitize=address -c "${llvm_ir}" -o "${object_file}"; then
    if ! object_has_asan_hooks "${object_file}"; then
      fail "ASan instrumentation produced no ASan hooks in ${object_file}"
    fi
    echo "[noria-tests] native ASan instrumentation active for ${executable##*/}"
    "${CLANG}" "${object_file}" -lm -fsanitize=address -o "${executable}"
    return
  fi

  if [[ -z "${LLC}" ]]; then
    fail "llc is required to assemble IR Apple clang cannot ASan-compile"
  fi
  echo "[noria-tests] Darwin ASan one-step failed for ${executable##*/}; assembling with llc (no ASan hooks)"
  "${LLC}" -relocation-model=pic -filetype=obj "${llvm_ir}" -o "${object_file}"
  "${CLANG}" "${object_file}" -lm -o "${executable}"
}

instrument_ir_with_asan() {
  local llvm_ir="$1"
  local instrumented="$2"

  if [[ -z "${OPT}" ]]; then
    fail "opt is required for NORIA_NATIVE_ASAN instrumentation"
  fi

  local tmp="${instrumented}.tmp.ll"
  if "${OPT}" -passes=asan -S "${llvm_ir}" -o "${tmp}" 2>/dev/null; then
    :
  elif "${OPT}" -passes='module(asan-module),function(asan)' -S "${llvm_ir}" -o "${tmp}" 2>/dev/null; then
    :
  elif "${OPT}" -passes=asan-module -S "${llvm_ir}" -o "${tmp}" 2>/dev/null; then
    :
  else
    fail "failed to instrument ${llvm_ir} with LLVM AddressSanitizer passes"
  fi
  mv "${tmp}" "${instrumented}"
}

link_ir() {
  local llvm_ir="$1"
  local executable="$2"
  local force_asan="${3:-0}"
  local link_ir_path="${llvm_ir}"
  local use_asan=0

  if [[ "${NORIA_NATIVE_ASAN}" != "0" || "${force_asan}" != "0" ]]; then
    use_asan=1
  fi

  if [[ "${use_asan}" -eq 1 ]]; then
    if [[ -z "${CLANG}" ]]; then
      fail "clang is required for NORIA_NATIVE_ASAN linking"
    fi
    if [[ "$(uname -s)" == "Darwin" ]]; then
      link_darwin_asan "${llvm_ir}" "${executable}"
    else
      local instrumented="${llvm_ir%.ll}.asan.ll"
      instrument_ir_with_asan "${llvm_ir}" "${instrumented}"
      if ! grep -Eq '__asan_(init|report_)' "${instrumented}"; then
        fail "ASan instrumentation produced no ASan hooks in ${instrumented}"
      fi
      echo "[noria-tests] native ASan instrumentation active for ${executable##*/}"
      "${CLANG}" "${instrumented}" -lm -fsanitize=address -o "${executable}"
    fi
  else
    # Homebrew opt IR can include memory() attributes Apple clang rejects. Assemble
    # with the same LLVM's llc, then link the object with the host clang.
    if [[ -n "${LLC}" ]]; then
      local object_file="${executable}.o"
      "${LLC}" -relocation-model=pic -filetype=obj "${link_ir_path}" -o "${object_file}"
      "${CLANG}" "${object_file}" -lm -o "${executable}"
    else
      "${CLANG}" "${link_ir_path}" -lm -o "${executable}"
    fi
  fi
}

asan_run_env() {
  if [[ "$(uname -s)" == "Darwin" ]]; then
    printf 'detect_leaks=0:halt_on_error=1'
  else
    printf 'detect_leaks=1:halt_on_error=1'
  fi
}

# Programs can read stdin, so every launch names its input. The default is empty input, which
# keeps a test run from ever waiting on the terminal. A case that needs input sets
# NORIA_TEST_STDIN for one call: `NORIA_TEST_STDIN=file run_leak_check ...`.
NORIA_TEST_STDIN="${NORIA_TEST_STDIN:-/dev/null}"

run_linked_executable() {
  local executable="$1"
  shift
  if [[ "${NORIA_NATIVE_ASAN}" != "0" ]]; then
    ASAN_OPTIONS="$(asan_run_env)" "${executable}" "$@" <"${NORIA_TEST_STDIN}"
  else
    "${executable}" "$@" <"${NORIA_TEST_STDIN}"
  fi
}
