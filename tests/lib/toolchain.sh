# shellcheck shell=bash
# Locating clang and the LLVM tools.
# Sourced by tests/run_examples.sh; relies on its globals.

resolve_tool() {
  local tool="$1"

  if [[ -n "${LLVM_BIN}" && -x "${LLVM_BIN}/${tool}" ]]; then
    printf '%s\n' "${LLVM_BIN}/${tool}"
    return
  fi

  if command -v "${tool}"; then
    return
  fi

  return 0
}

resolve_host_clang() {
  if [[ -x /usr/bin/clang ]]; then
    printf '%s\n' /usr/bin/clang
    return
  fi

  resolve_tool clang
}
