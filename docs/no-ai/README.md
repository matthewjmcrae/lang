# No-AI bugs

Most of Noria is written with AI agents, under the rules in [AGENTS.md](../../AGENTS.md). Some bugs are kept back for Matt, the maintainer, to fix by hand. They carry the `no-ai` label. This page says which bugs get that label, and keeps a write-up of each one once it is fixed.

Bugs are chosen for how much they teach per hour of work, not for how hard they are or how long they take. A bug that takes an afternoon and shows how two compiler stages depend on each other is a better pick than one that takes a week of reading unfamiliar code.

The list fills up during V2.5 hardening. Once the V2.5 features are merged, the QA agent and the fuzzer run daily, and the agents that file their bugs decide which ones get the label. The target is 8 to 10 bugs.

Larger hand-written work, such as the borrow checker ([#50](https://github.com/matthewjmcrae/lang/issues/50)) and the monomorphization termination rule ([#51](https://github.com/matthewjmcrae/lang/issues/51)), also carries `no-ai`. Those are features, not bugs, and don't count toward this list.

- [Open no-ai bugs](https://github.com/matthewjmcrae/lang/issues?q=is%3Aissue+is%3Aopen+label%3Abug+label%3Ano-ai)
- [Fixed no-ai bugs](#fixed-bugs)

## What no-ai means

Not decided yet.
<!-- TODO(Matt): decide what "no AI" covers for these bugs (diagnosis, fix, tests, review), then replace this section. -->

What is decided: agents never diagnose or fix a `no-ai` bug. [AGENTS.md](../../AGENTS.md) tells them to stop and tell Matt.

## Flagging a bug

This section is for any agent that files a `[BUG]` issue. Decide when you file the bug. Matt removes the label from any bug that doesn't fit.

First, check whether there is room:

```sh
gh issue list --label bug --label no-ai --state all --json number,title --limit 100
```

Count open and closed issues together. If there are already 10, stop: don't add the label. Mention the bug under "no-ai candidates" in your final report instead.

Add the label only if **all** of these hold:

1. **The cause is in the compiler or the standard library**, not in tests, scripts, CI, the build or a single platform.
2. **It belongs to one of the areas below**, and fewer than 3 `no-ai` bugs (open or closed) are already in that area.
3. **It is small and repeatable.** Your shrunk program is under about 30 lines, and it shows the bug on demand.
4. **Nothing is waiting on it.** It doesn't block a feature, a release or another issue. A `no-ai` bug waits until Matt gets to it.
5. **The fix is probably not mechanical.** A rename, a reworded message, or a one-line check your hunch already points to teaches little.

Don't add the label to a crash that only happens on extreme input, such as very deep nesting or a huge file.

| Area | Symptoms | What fixing it teaches |
| --- | --- | --- |
| Ownership and drops | A leak, a double free, a use after free, or a value dropped too early | Where the compiler inserts drops and clones, and which values own memory |
| Generic specialization | A valid generic program is rejected, the wrong specialization is used, or a type argument is lost | How generic code becomes concrete code |
| LLVM IR | `opt`, `llc` or `clang` rejects the IR, or `-O0` and `-O2` disagree | What LLVM requires of its input, and where undefined behaviour comes from |
| Stage interaction | Each stage looks right alone, but together they give a wrong result. For example, a name that is fine in Noria clashes in the IR | The guarantees each stage gives the next, in [ENGINEERING.md](../ENGINEERING.md) |

When you add the label, file with `--label bug --label no-ai`, and end the issue body with this section:

```markdown
## Why no-ai

<area>: <the reason, in a few words>
```

## Fixing one

The PR that fixes a `no-ai` bug also adds its write-up, `docs/no-ai/<issue>-<short-name>.md`, and a row in [Fixed bugs](#fixed-bugs). The PR description links to the write-up.

Write-up template:

```markdown
# #<issue>: <the symptom, in a few words>

Area: <area> · PR: #<number> · Time: about <N> hours

## Symptom

What went wrong, and the smallest program that shows it.

## Root cause

What the compiler did wrong, and where.

## Invariant broken

Which rule should have held but didn't. Name the stage guarantee in docs/ENGINEERING.md if there is one.

## Fix

What changed, and why the fix goes there rather than somewhere else.

## Regression test

What the test checks. Confirm it fails without the fix.

## What I learned

One or two sentences.
```

## Fixed bugs

| Issue | Area | Lesson | Write-up |
| --- | --- | --- | --- |
| None yet | | | |
