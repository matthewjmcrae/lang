# shellcheck shell=bash
# Checks for the line-number debug info that `noria -g` emits.
# Sourced by tests/run_examples.sh; relies on its globals.

# Prints the number of the first line of a file that contains a fixed string.
line_number_of() {
  local file="$1"
  local text="$2"
  grep -nF -m1 -- "${text}" "${file}" | cut -d: -f1
}

# Prints the address of a function in an executable. macOS prefixes symbol names with `_`.
function_address() {
  local executable="$1"
  local name="$2"
  "${LLVM_NM}" --defined-only "${executable}" |
    awk -v plain="${name}" -v prefixed="_${name}" \
      '$3 == plain || $3 == prefixed { print $1; exit }'
}

# Fails unless the first address of a function maps back to that function at the expected
# source position. The position is a prefix such as `/path/file.noria:12:` or `/path/file.noria:`.
assert_symbolizes_to() {
  local executable="$1"
  local name="$2"
  local expected="$3"

  set_case "symbolize ${name} in ${executable##*/}"
  local address
  address="$(function_address "${executable}" "${name}")"
  [[ -n "${address}" ]] || fail "no function ${name} in ${executable}"

  local symbolized
  symbolized="$("${LLVM_SYMBOLIZER}" --obj="${executable}" "0x${address}")"
  if ! grep -qxF -- "${name}" <<<"${symbolized}" || ! grep -qF -- "${expected}" <<<"${symbolized}"; then
    fail "expected ${name} at ${expected}, but llvm-symbolizer reported: ${symbolized}"
  fi
}

# Fails unless the debug info records a function as inlined into a call on the given line.
assert_inlined_at_line() {
  local executable="$1"
  local callee="$2"
  local call_line="$3"

  set_case "${callee} inlined at line ${call_line} in ${executable##*/}"
  # macOS keeps the debug info beside the executable, in its .dSYM folder.
  local debug_file="${executable}"
  if [[ -d "${executable}.dSYM" ]]; then
    debug_file="${executable}.dSYM"
  fi

  # llvm-dwarfdump prints each entry as a block of attribute lines that ends with a blank line.
  "${LLVM_DWARFDUMP}" --debug-info "${debug_file}" |
    awk -v callee="\"${callee}\"" -v call_line="(${call_line})" '
      /DW_TAG_inlined_subroutine/ { inside = 1; named = 0; lined = 0; next }
      inside && /^[[:space:]]*$/ { inside = 0 }
      inside && /DW_AT_abstract_origin/ && index($0, callee) { named = 1 }
      inside && /DW_AT_call_line/ && index($0, call_line) { lined = 1 }
      inside && named && lined { found = 1 }
      END { exit found ? 0 : 1 }
    ' || fail "debug info of ${executable} does not show ${callee} inlined at line ${call_line}"
}
