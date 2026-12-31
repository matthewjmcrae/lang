# shellcheck shell=bash
# Per-case expectations: exit codes, stdout, runtime failures and compile diagnostics.
# Sourced by tests/run_examples.sh; relies on its globals.

run_native_exit_test() {
  local source="$1"
  local expected_exit="$2"
  local name
  name="$(basename "${source}" .noria)"
  local llvm_ir="${TEST_OUT_DIR}/${name}.ll"
  local executable="${TEST_OUT_DIR}/${name}"

  set_case "native ${source#${ROOT_DIR}/}"
  if [[ -z "${CLANG}" ]]; then
    echo "[noria-tests] skip native ${source#${ROOT_DIR}/}: clang not found"
    return
  fi

  echo "[noria-tests] native ${source#${ROOT_DIR}/} -> exit ${expected_exit}"
  link_ir "${llvm_ir}" "${executable}"

  local actual_exit
  if run_linked_executable "${executable}"; then
    actual_exit=0
  else
    actual_exit="$?"
  fi

  if [[ "${actual_exit}" != "${expected_exit}" ]]; then
    fail "expected exit ${expected_exit}, got ${actual_exit} for ${source}"
  fi
}

run_native_failure_test() {
  local source="$1"
  local expected_exit="$2"
  local expected_stderr="${3:-}"
  local name
  name="$(basename "${source}" .noria)"
  local llvm_ir="${TEST_OUT_DIR}/${name}.ll"
  local executable="${TEST_OUT_DIR}/${name}"
  local stderr_file="${TEST_OUT_DIR}/${name}.runtime.stderr"

  set_case "native failure ${source#${ROOT_DIR}/}"
  if [[ -z "${CLANG}" ]]; then
    echo "[noria-tests] skip native failure ${source#${ROOT_DIR}/}: clang not found"
    return
  fi

  echo "[noria-tests] native failure ${source#${ROOT_DIR}/} -> exit ${expected_exit}"
  link_ir "${llvm_ir}" "${executable}"

  local actual_exit
  if [[ -n "${expected_stderr}" ]]; then
    if run_linked_executable "${executable}" >/dev/null 2>"${stderr_file}"; then
      actual_exit=0
    else
      actual_exit="$?"
    fi
  else
    if run_linked_executable "${executable}"; then
      actual_exit=0
    else
      actual_exit="$?"
    fi
  fi

  if [[ "${actual_exit}" != "${expected_exit}" ]]; then
    fail "expected exit ${expected_exit}, got ${actual_exit} for ${source}"
  fi

  if [[ -n "${expected_stderr}" ]]; then
    grep -q "${expected_stderr}" "${stderr_file}"
  fi
}

run_optimized_native_failure_test() {
  local source="$1"
  local expected_exit="$2"
  local expected_stderr="$3"
  local name
  name="$(basename "${source}" .noria)"
  local llvm_ir="${TEST_OUT_DIR}/${name}_optimized.ll"
  local executable="${TEST_OUT_DIR}/${name}_optimized"
  local stderr_file="${TEST_OUT_DIR}/${name}.optimized.runtime.stderr"

  set_case "optimized native failure ${source#${ROOT_DIR}/}"
  if [[ -z "${CLANG}" ]]; then
    echo "[noria-tests] skip optimized native failure ${source#${ROOT_DIR}/}: clang not found"
    return
  fi
  if [[ -z "${OPT}" ]]; then
    echo "[noria-tests] skip optimized native failure ${source#${ROOT_DIR}/}: opt not found"
    return
  fi

  echo "[noria-tests] optimized native failure ${source#${ROOT_DIR}/} -> exit ${expected_exit}"
  compile_optimized_ir "${source}" "${llvm_ir}"
  link_ir "${llvm_ir}" "${executable}"

  local actual_exit
  if run_linked_executable "${executable}" >/dev/null 2>"${stderr_file}"; then
    actual_exit=0
  else
    actual_exit="$?"
  fi

  if [[ "${actual_exit}" != "${expected_exit}" ]]; then
    fail "expected exit ${expected_exit}, got ${actual_exit} for optimized ${source}"
  fi

  grep -q "${expected_stderr}" "${stderr_file}"
}

run_optimized_native_exit_test() {
  local source="$1"
  local expected_exit="$2"
  local name
  name="$(basename "${source}" .noria)"
  local llvm_ir="${TEST_OUT_DIR}/${name}_optimized.ll"
  local executable="${TEST_OUT_DIR}/${name}_optimized"

  set_case "optimized native ${source#${ROOT_DIR}/}"
  if [[ -z "${CLANG}" ]]; then
    echo "[noria-tests] skip optimized native ${source#${ROOT_DIR}/}: clang not found"
    return
  fi
  if [[ -z "${OPT}" ]]; then
    echo "[noria-tests] skip optimized native ${source#${ROOT_DIR}/}: opt not found"
    return
  fi

  echo "[noria-tests] optimized native ${source#${ROOT_DIR}/} -> exit ${expected_exit}"
  compile_optimized_ir "${source}" "${llvm_ir}"
  link_ir "${llvm_ir}" "${executable}"

  local actual_exit
  if run_linked_executable "${executable}"; then
    actual_exit=0
  else
    actual_exit="$?"
  fi

  if [[ "${actual_exit}" != "${expected_exit}" ]]; then
    fail "expected exit ${expected_exit}, got ${actual_exit} for optimized ${source}"
  fi
}

run_optimized_native_stdout_test() {
  local source="$1"
  local expected_file="$2"
  local name
  name="$(basename "${source}" .noria)"
  local llvm_ir="${TEST_OUT_DIR}/${name}_optimized_stdout.ll"
  local executable="${TEST_OUT_DIR}/${name}_optimized_stdout"
  local actual_file="${TEST_OUT_DIR}/${name}.optimized.stdout"

  set_case "optimized native stdout ${source#${ROOT_DIR}/}"
  if [[ -z "${CLANG}" ]]; then
    echo "[noria-tests] skip optimized native stdout ${source#${ROOT_DIR}/}: clang not found"
    return
  fi
  if [[ -z "${OPT}" ]]; then
    echo "[noria-tests] skip optimized native stdout ${source#${ROOT_DIR}/}: opt not found"
    return
  fi

  echo "[noria-tests] optimized native stdout ${source#${ROOT_DIR}/}"
  compile_optimized_ir "${source}" "${llvm_ir}"
  link_ir "${llvm_ir}" "${executable}"
  run_linked_executable "${executable}" >"${actual_file}"

  if ! diff -u "${expected_file}" "${actual_file}"; then
    fail "optimized stdout mismatch for ${source}"
  fi
}

run_native_stdout_test() {
  local source="$1"
  local expected_file="$2"
  local name
  name="$(basename "${source}" .noria)"
  local llvm_ir="${TEST_OUT_DIR}/${name}.ll"
  local executable="${TEST_OUT_DIR}/${name}_stdout"
  local actual_file="${TEST_OUT_DIR}/${name}.stdout"

  set_case "native stdout ${source#${ROOT_DIR}/}"
  if [[ -z "${CLANG}" ]]; then
    echo "[noria-tests] skip stdout ${source#${ROOT_DIR}/}: clang not found"
    return
  fi

  echo "[noria-tests] stdout ${source#${ROOT_DIR}/}"
  link_ir "${llvm_ir}" "${executable}"
  run_linked_executable "${executable}" >"${actual_file}"

  if ! diff -u "${expected_file}" "${actual_file}"; then
    fail "stdout mismatch for ${source}"
  fi
}

# Like run_native_stdout_test, for a program that reads stdin or its arguments: the program
# gets <stdin-file> as stdin and any further arguments as its command line.
run_native_stdin_test() {
  local source="$1"
  local stdin_file="$2"
  local expected_file="$3"
  shift 3
  local name
  name="$(basename "${source}" .noria)"
  local llvm_ir="${TEST_OUT_DIR}/${name}.ll"
  local executable="${TEST_OUT_DIR}/${name}_stdin"
  local actual_file="${TEST_OUT_DIR}/${name}.stdin.stdout"

  set_case "native stdin ${source#${ROOT_DIR}/}"
  if [[ -z "${CLANG}" ]]; then
    echo "[noria-tests] skip stdin ${source#${ROOT_DIR}/}: clang not found"
    return
  fi

  echo "[noria-tests] stdin ${source#${ROOT_DIR}/} < ${stdin_file#${ROOT_DIR}/}"
  link_ir "${llvm_ir}" "${executable}"
  NORIA_TEST_STDIN="${stdin_file}" run_linked_executable "${executable}" "$@" >"${actual_file}"

  if ! diff -u "${expected_file}" "${actual_file}"; then
    fail "stdout mismatch for ${source} with stdin ${stdin_file}"
  fi
}

expect_compile_failure() {
  local source="$1"
  local name
  name="$(basename "${source}" .noria)"
  local stderr_file="${TEST_OUT_DIR}/${name}.stderr"

  set_case "compile failure ${source#${ROOT_DIR}/}"
  echo "[noria-tests] expect failure ${source#${ROOT_DIR}/}"
  local status
  if run_noria "${source}" -o "${TEST_OUT_DIR}/${name}.ll" >"${TEST_OUT_DIR}/${name}.stdout" 2>"${stderr_file}"; then
    status=0
  else
    status="$?"
  fi

  if [[ "${status}" == "0" ]]; then
    fail "expected compile failure for ${source}"
  fi

  grep -q "typecheck:" "${stderr_file}"
}

expect_compile_failure_contains() {
  local source="$1"
  local expected="$2"
  local name
  name="$(basename "${source}" .noria)"
  local stderr_file="${TEST_OUT_DIR}/${name}.stderr"

  set_case "compile failure ${source#${ROOT_DIR}/}"
  echo "[noria-tests] expect failure ${source#${ROOT_DIR}/}"
  local status
  if run_noria "${source}" -o "${TEST_OUT_DIR}/${name}.ll" >"${TEST_OUT_DIR}/${name}.stdout" 2>"${stderr_file}"; then
    status=0
  else
    status="$?"
  fi

  if [[ "${status}" == "0" ]]; then
    fail "expected compile failure for ${source}"
  fi

  grep -q "${expected}" "${stderr_file}"
}

expect_entry_point_failure() {
  local source="$1"
  local expected="$2"
  local name
  name="$(basename "${source}" .noria)"
  local ir_path="${TEST_OUT_DIR}/entry-${name}.ll"
  local executable_path="${TEST_OUT_DIR}/entry-${name}"
  local ir_stderr="${TEST_OUT_DIR}/entry-${name}.ir.stderr"
  local native_stderr="${TEST_OUT_DIR}/entry-${name}.native.stderr"

  rm -f "${ir_path}" "${executable_path}" "${executable_path}.ll"

  set_case "entry-point IR failure ${source#${ROOT_DIR}/}"
  echo "[noria-tests] expect entry-point IR failure ${source#${ROOT_DIR}/}"
  local status
  if run_noria "${source}" -o "${ir_path}" >/dev/null 2>"${ir_stderr}"; then
    status=0
  else
    status="$?"
  fi
  if [[ "${status}" == "0" ]]; then
    fail "expected entry-point compilation failure for ${source}"
  fi
  [[ ! -e "${ir_path}" ]] || fail "compiler wrote IR for invalid entry point ${source}"
  grep -Fq "${source}:" "${ir_stderr}"
  grep -Fq "typecheck: ${expected}" "${ir_stderr}"

  set_case "entry-point native failure ${source#${ROOT_DIR}/}"
  echo "[noria-tests] expect entry-point native failure ${source#${ROOT_DIR}/}"
  if run_noria build "${source}" -o "${executable_path}" >/dev/null 2>"${native_stderr}"; then
    status=0
  else
    status="$?"
  fi
  if [[ "${status}" == "0" ]]; then
    fail "expected entry-point native build failure for ${source}"
  fi
  [[ ! -e "${executable_path}" ]] || fail "compiler linked invalid entry point ${source}"
  [[ ! -e "${executable_path}.ll" ]] || fail "compiler wrote native LLVM IR for ${source}"
  grep -Fq "${source}:" "${native_stderr}"
  grep -Fq "typecheck: ${expected}" "${native_stderr}"
}
