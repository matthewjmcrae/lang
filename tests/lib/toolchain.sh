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

# Windows (MSYS2). The compiler is a native Windows program: it prints paths in
# the D:/dir form, names executables *.exe, and Noria programs write CRLF.
is_windows() {
  [[ "${OSTYPE:-}" == msys* || "${OSTYPE:-}" == cygwin* ]]
}

if is_windows; then
  EXE_SUFFIX=".exe"
else
  EXE_SUFFIX=""
fi

# Absolute path in the form the compiler prints, so diagnostics can be matched
# against it: D:/dir on Windows, unchanged elsewhere.
native_path() {
  if is_windows; then
    cygpath -m "$1"
  else
    printf '%s\n' "$1"
  fi
}

is_absolute_path() {
  [[ "$1" == /* ]] || { is_windows && [[ "$1" =~ ^[A-Za-z]:[/\\] ]]; }
}

# A directory as a PATH entry. D:/dir has a colon, which PATH cannot hold.
path_entry() {
  if is_windows; then
    cygpath -u "$1"
  else
    printf '%s\n' "$1"
  fi
}

# diff for program stdout: on Windows the C runtime writes \n as \r\n, and the
# .expected files are LF.
diff_stdout() {
  if is_windows; then
    diff -u --strip-trailing-cr "$@"
  else
    diff -u "$@"
  fi
}
