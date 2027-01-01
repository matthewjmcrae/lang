# shellcheck shell=bash
# Invoking the compiler under test and checking the IR it emits.
# Sourced by tests/run_examples.sh; relies on its globals.

run_noria() {
  if [[ -n "${NORIA_PREFIX}" ]]; then
    "${NORIA_PREFIX_ARGS[@]}" "${NORIA}" "$@"
  else
    "${NORIA}" "$@"
  fi
}

# Invoke as `noria` from PATH so argv[0] is not a filesystem path.
invoke_noria_on_path() {
  local bin_dir="$1"
  shift
  local -a cmd=()
  if [[ -n "${NORIA_PREFIX}" ]]; then
    cmd+=("${NORIA_PREFIX_ARGS[@]}")
  fi
  cmd+=(noria)
  cmd+=("$@")
  env -u NORIA_STDLIB PATH="$(path_entry "${bin_dir}")${PATH:+:${PATH}}" "${cmd[@]}"
}

compile_example() {
  local source="$1"
  local name
  name="$(basename "${source}" .noria)"
  local llvm_ir="${TEST_OUT_DIR}/${name}.ll"

  set_case "compile ${source#${ROOT_DIR}/}"
  echo "[noria-tests] compile ${source#${ROOT_DIR}/}"
  run_noria "${source}" -o "${llvm_ir}"
  test -s "${llvm_ir}"
  assert_unique_instruction_names "${llvm_ir}"
}

assert_unique_instruction_names() {
  local llvm_ir="$1"
  awk '
    BEGIN { in_fn = 0; depth = 0 }
    /^define / {
      delete names
      in_fn = 1
      depth = 0
    }
    in_fn {
      for (i = 1; i <= length($0); ++i) {
        ch = substr($0, i, 1)
        if (ch == "{") depth++
        else if (ch == "}") {
          depth--
          if (depth == 0) {
            in_fn = 0
            next
          }
        }
      }
      line = $0
      sub(/^[[:space:]]+/, "", line)
      if (line ~ /^%[^=]+ = /) {
        name = line
        sub(/ = .*/, "", name)
        if (name in names) {
          print "duplicate instruction name " name " in " FILENAME > "/dev/stderr"
          exit 1
        }
        names[name] = 1
      }
    }
  ' "${llvm_ir}"
}

compile_optimized_ir() {
  local source="$1"
  local llvm_ir="$2"
  run_noria -O2 "${source}" -o "${llvm_ir}"
  test -s "${llvm_ir}"
}
