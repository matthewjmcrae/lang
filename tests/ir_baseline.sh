#!/usr/bin/env bash
# Records or checks what the compiler emits for every example program.
#
# For each tracked examples/**/*.noria, the compiler runs at -O0 and the
# baseline keeps:
#   <name>.ll      the LLVM IR, when compilation succeeds
#   <name>.stderr  the diagnostics, when compilation fails or prints anything
#
# Usage:
#   tests/ir_baseline.sh            compare against tests/ir-baseline/ (exit 1 on any difference)
#   tests/ir_baseline.sh --update   rewrite tests/ir-baseline/ from the current compiler
#
# BUILD_DIR follows the same convention as tests/run_examples.sh.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="${BUILD_DIR:-build}"
if [[ "${BUILD_DIR}" != /* ]]; then
  BUILD_DIR="${ROOT_DIR}/${BUILD_DIR}"
fi
NORIA="${BUILD_DIR}/noria"
BASELINE_DIR="${ROOT_DIR}/tests/ir-baseline"

mode="check"
case "${1:-}" in
  "") ;;
  --update) mode="update" ;;
  *)
    echo "usage: $0 [--update]" >&2
    exit 2
    ;;
esac

[[ -x "${NORIA}" ]] || {
  echo "ir-baseline: compiler not found at ${NORIA}; build first or set BUILD_DIR" >&2
  exit 2
}

actual_dir="$(mktemp -d)"
trap 'rm -rf "${actual_dir}"' EXIT

# Diagnostics print the source path as given, so compile with repo-relative paths.
cd "${ROOT_DIR}"
count=0
while IFS= read -r source; do
  relative="${source#examples/}"
  stem="${actual_dir}/${relative%.noria}"
  mkdir -p "$(dirname "${stem}")"
  if env -u NORIA_STDLIB "${NORIA}" --stdlib stdlib "${source}" -o "${stem}.ll" \
    2>"${stem}.stderr"; then
    [[ -s "${stem}.stderr" ]] || rm -f "${stem}.stderr"
  else
    rm -f "${stem}.ll"
  fi
  count=$((count + 1))
done < <(git ls-files 'examples/*.noria')

if [[ "${mode}" == "update" ]]; then
  rm -rf "${BASELINE_DIR}"
  mkdir -p "${BASELINE_DIR}"
  cp -R "${actual_dir}/." "${BASELINE_DIR}/"
  echo "ir-baseline: recorded ${count} examples in ${BASELINE_DIR#"${ROOT_DIR}/"}"
  exit 0
fi

if diff -rq "${BASELINE_DIR}" "${actual_dir}" >/dev/null; then
  echo "ir-baseline: ${count} examples match"
  exit 0
fi

echo "ir-baseline: output differs from ${BASELINE_DIR#"${ROOT_DIR}/"}" >&2
diff -rq "${BASELINE_DIR}" "${actual_dir}" | sed "s|${actual_dir}|<current>|g" >&2 || true
echo "first differences:" >&2
diff -ru "${BASELINE_DIR}" "${actual_dir}" | sed "s|${actual_dir}|<current>|g" | head -n 60 >&2 || true
exit 1
