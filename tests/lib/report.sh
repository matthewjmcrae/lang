# shellcheck shell=bash
# Failure reporting and phase/case tracking.
# Sourced by tests/run_examples.sh; relies on its globals.

print_failure_context() {
  printf '[noria-tests] phase: %s\n' "${CURRENT_PHASE}" >&2
  if [[ -n "${CURRENT_CASE}" ]]; then
    printf '[noria-tests] case: %s\n' "${CURRENT_CASE}" >&2
  fi
  printf '[noria-tests] artifacts: %s\n' "${TEST_OUT_DIR}" >&2
}

report_failure() {
  local status="$1"
  local command="$2"
  local location="$3"

  trap - ERR
  printf '[noria-tests] failed command (%s): %s\n' "${location}" "${command}" >&2
  print_failure_context
  exit "${status}"
}

fail() {
  printf '[noria-tests] error: %s\n' "$1" >&2
  print_failure_context
  exit 1
}

phase() {
  CURRENT_PHASE="$1"
  CURRENT_CASE=""
  echo "[noria-tests] ${CURRENT_PHASE}"
}

set_case() {
  CURRENT_CASE="$1"
}
