# shellcheck shell=bash
# Leak checks for native programs (valgrind, ASan or macOS leaks).
# Sourced by tests/run_examples.sh; relies on its globals.

resolve_leak_checker() {
  if command -v valgrind >/dev/null 2>&1; then
    printf 'valgrind\n'
    return
  fi
  if [[ "$(uname -s)" == "Linux" && -n "${CLANG}" ]]; then
    printf 'asan\n'
    return
  fi
  if [[ "$(uname -s)" == "Darwin" && -x /usr/bin/leaks ]]; then
    printf 'leaks\n'
    return
  fi
  printf 'none\n'
}

run_leak_check() {
  local source="$1"
  local name
  name="$(basename "${source}" .noria)"
  local llvm_ir="${TEST_OUT_DIR}/${name}.ll"
  local executable="${TEST_OUT_DIR}/${name}_leak"
  local report="${TEST_OUT_DIR}/${name}.leak.txt"
  local checker

  set_case "leak ${source#${ROOT_DIR}/}"
  if [[ "${NORIA_RUN_LEAK_CHECKS}" == "0" ]]; then
    return
  fi

  checker="$(resolve_leak_checker)"

  if [[ -z "${CLANG}" ]]; then
    if [[ "${NORIA_REQUIRE_LEAK_CHECKS}" != "0" ]]; then
      fail "clang is required for leak checks"
    fi
    echo "[noria-tests] skip leak ${source#${ROOT_DIR}/}: clang not found"
    return
  fi

  if [[ ! -f "${llvm_ir}" ]]; then
    fail "missing LLVM IR for leak check: ${llvm_ir}"
  fi

  if [[ "${checker}" == "none" ]]; then
    if [[ "${NORIA_REQUIRE_LEAK_CHECKS}" != "0" ]]; then
      fail "no leak checker available (need valgrind, ASan, or /usr/bin/leaks)"
    fi
    echo "[noria-tests] skip leak ${source#${ROOT_DIR}/}: no leak checker available"
    return
  fi

  echo "[noria-tests] leak ${source#${ROOT_DIR}/} (${checker})"
  case "${checker}" in
  valgrind)
    link_ir "${llvm_ir}" "${executable}"
    valgrind --leak-check=full --show-leak-kinds=definite --error-exitcode=1 \
      "${executable}" <"${NORIA_TEST_STDIN}" >/dev/null
    ;;
  asan)
    # Force ASan instrumentation of generated IR (do not rely on the runtime alone).
    link_ir "${llvm_ir}" "${executable}" 1
    ASAN_OPTIONS=detect_leaks=1:halt_on_error=1 "${executable}" <"${NORIA_TEST_STDIN}" >/dev/null
    ;;
  leaks)
    link_ir "${llvm_ir}" "${executable}"
    # Modern macOS requires get-task-allow for /usr/bin/leaks to attach.
    local entitlements="${TEST_OUT_DIR}/leaks.entitlements.plist"
    if [[ ! -f "${entitlements}" ]]; then
      cat >"${entitlements}" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>com.apple.security.get-task-allow</key>
  <true/>
</dict>
</plist>
EOF
    fi
    if command -v codesign >/dev/null 2>&1; then
      codesign -s - -f --entitlements "${entitlements}" "${executable}" >/dev/null 2>&1 ||
        fail "failed to codesign ${executable} for macOS leaks inspection"
    fi
    # macOS `leaks` often exits 0 even when leaks are reported; parse the summary.
    # Capture status immediately; never read $? after `!`.
    local status=0
    MallocStackLogging=1 /usr/bin/leaks --atExit -- "${executable}" \
      <"${NORIA_TEST_STDIN}" >"${report}" 2>&1 || status=$?
    local classification
    classification="$("${MACOS_LEAKS_CLASSIFY}" "${status}" "${report}")"
    case "${classification}" in
    pass)
      ;;
    program_leak)
      fail "leak check failed for ${source} (see ${report})"
      ;;
    checker_unavailable)
      if [[ "${NORIA_REQUIRE_LEAK_CHECKS}" != "0" ]]; then
        fail "macOS leaks could not inspect ${source} (exit 255)"
      fi
      echo "[noria-tests] skip leak ${source#${ROOT_DIR}/}: leaks inspect failed"
      return
      ;;
    checker_error)
      fail "macOS leaks invocation failed for ${source} (exit ${status}; see ${report})"
      ;;
    *)
      fail "unknown macOS leaks classification: ${classification}"
      ;;
    esac
    ;;
  *)
    fail "unknown leak checker: ${checker}"
    ;;
  esac
}
