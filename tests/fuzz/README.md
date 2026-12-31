# Fuzz inputs

How to run the fuzzer and handle a finding is in the "Fuzzing" section of
[docs/ENGINEERING.md](../../docs/ENGINEERING.md). This file says what the two folders hold.

| Folder | Contents |
| --- | --- |
| `corpus/` | A few small hand-written seeds. The example programs are added automatically when the fuzzer runs, so don't copy them here |
| `regressions/` | One input for every fixed bug the fuzzer found. Each must keep passing |

`just fuzz-replay` runs every file in both folders once, and CI runs it on every pull request.

## Adding a regression input

Add it in the pull request that fixes the bug, so the replay fails before the fix and passes
after it.

- Use the minimised input (`tests/fuzz/fuzz.sh minimize <crash-file>`).
- Name it after the issue: `<issue number>-<short-description>.noria`, for example
  `175-long-operator-chain.noria`.
- Keep it under the `max_len` in `compile_fuzzer.options`. Longer inputs are cut off when
  replayed and would no longer test the bug.
- If the input is a readable program, also add it to `examples/invalid`, `examples/invalid_syntax`
  or `examples/basic` with its baseline, so the normal test suite covers it too.
