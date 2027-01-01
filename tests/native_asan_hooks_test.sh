#!/usr/bin/env bash
# object_has_asan_hooks must find the hooks even when nm is still writing after
# the first match. run_examples.sh uses pipefail, so nm dying of SIGPIPE there
# turned into a false "no ASan hooks" failure (#231).
set -Eeuo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

source "${ROOT_DIR}/tests/lib/native.sh"

# A stand-in nm: an ASan hook first, then far more than a pipe buffer holds, so
# an early-exiting reader always leaves it with output still to write.
cat >"${TMP_DIR}/nm" <<'EOF'
#!/usr/bin/env bash
printf '                 U ___asan_init\n'
awk 'BEGIN { for (i = 0; i < 100000; i++) print "0000000000000000 t _filler" }'
EOF
chmod +x "${TMP_DIR}/nm"
PATH="${TMP_DIR}:${PATH}"

if ! object_has_asan_hooks "${TMP_DIR}/unused.o"; then
  echo "FAIL: ASan hooks not found when nm keeps writing after the first match" >&2
  exit 1
fi

echo "native_asan_hooks_test: ok"
