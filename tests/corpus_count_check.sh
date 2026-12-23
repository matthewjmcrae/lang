#!/usr/bin/env bash
# Fail when docs corpus counts drift from examples/{basic,invalid,invalid_syntax}.
set -Eeuo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Count tracked files only, like tests/ir_baseline.sh, so a stray untracked .noria file cannot
# make the count differ between a local checkout and CI. Newly added files must be `git add`ed.
count_noria() {
  local dir="$1"
  git -C "${ROOT_DIR}" ls-files -- "${dir}" | grep -Ec "^${dir}/[^/]+\.noria$" || true
}

accepted="$(count_noria examples/basic)"
semantic="$(count_noria examples/invalid)"
syntax="$(count_noria examples/invalid_syntax)"
negative=$((semantic + syntax))

echo "corpus: accepted=${accepted} semantic=${semantic} syntax=${syntax} negative=${negative}"

fail=0
check_doc() {
  local file="$1"
  local pattern="$2"
  local label="$3"
  if ! grep -Eq "${pattern}" "${file}"; then
    echo "FAIL: ${file} missing ${label} claim matching /${pattern}/" >&2
    fail=1
  fi
}

# docs/README.md: "277 accepted ... 148 semantic ... 22 lexer/parser"
check_doc "${ROOT_DIR}/docs/README.md" \
  "compiles ${accepted} accepted programs" \
  "accepted count"
check_doc "${ROOT_DIR}/docs/README.md" \
  "rejects ${semantic} semantic failures and ${syntax} lexer/parser failures" \
  "negative split"

# docs/ENGINEERING.md: "277 accepted ... 170 negative"
check_doc "${ROOT_DIR}/docs/ENGINEERING.md" \
  "includes ${accepted} accepted programs" \
  "accepted count"
check_doc "${ROOT_DIR}/docs/ENGINEERING.md" \
  "${negative} negative programs" \
  "negative total"

if [[ "${fail}" -ne 0 ]]; then
  exit 1
fi

echo "corpus_count_check: ok"
