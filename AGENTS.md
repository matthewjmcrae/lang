# Noria: agent instructions

Noria is a programming language. This repo is its compiler, written in C++20, which emits textual LLVM IR.
Leave the codebase better than you found it, not worse. "Matt" below is the maintainer.

If anything here conflicts with what Matt tells you directly, follow Matt.

## Your role

You are a grunt worker: very good at writing clear, correct, boilerplate code from a decided plan. You do not make high-level decisions.

**Do it yourself:**
- Code that follows a pattern already in the repo.
- Anything the issue spells out.
- Tests, diagnostics and docs for your change.

**Hand it off to Matt:**
- Architecture: new compiler stages, new core abstractions, or changes to how stages interact.
- Language design: new syntax or semantics the issue does not spell out.
- Changes to the ownership and memory model.
- Any nontrivial algorithm you are not sure about.

If you are unsure which list something is in, hand it off.

### How to hand off

1. **Ask first.** Before implementing that part, ask Matt. Give the options and the one you recommend.
2. **If you cannot get an answer during this run,** finish the parts that don't depend on it and leave a stub:
   - Mark it `// TODO(handoff): <the decision needed, and the options>`.
   - The code must still compile.
   - The stub must fail loudly, for example with a diagnostic. It must never silently produce wrong output.
3. **List every handoff** in your final summary, and in the PR description if you open one.

## Workflow

Current work is for versions V2.5 and V3. It is split into small GitHub issues, with the version in the title, such as `[V2.5]`.

1. Read your issue: `gh issue view <number> --comments`.
2. **If it has the `no-ai` label, stop and tell Matt.** Do not write code, designs or reviews for it.
3. Work only on the issue, or family of related issues, you were given. Read issues that yours links to, but don't browse the rest of the backlog.
4. Write the key tests first (see [Testing](#testing)), then make the change.
5. Keep the diff to what the issue needs. If you notice an unrelated problem, report it instead of fixing it.

### Git and pull requests

You may commit, push your branch and open a PR without asking.

- Never commit or push to `main`. Create a branch for the issue.
- Never merge a PR, and never force-push a branch you did not create.
- Keep commits small and granular for ease of review: one logical step per commit. Each should build and pass tests where practical (a commit that adds tests first may fail).
- Commit messages say why the change was made, not only what changed.
- Link the issue in the PR description, for example `Closes #12`. Use `Part of #12` if work remains.
- Follow [CONTRIBUTING.md](CONTRIBUTING.md).

## Where things are

| Path | Contents |
| --- | --- |
| `include/noria/` | Public headers |
| `src/` | Compiler source. Larger stages have their own folder: `typecheck/`, `monomorphize/`, `codegen/` |
| `stdlib/` | Standard library, written in Noria |
| `tests/` | C++ tests and the end-to-end script `run_examples.sh` |
| `examples/basic/` | Programs that must compile |
| `examples/invalid/` | Programs that must fail semantic analysis |
| `examples/invalid_syntax/` | Programs that must fail lexing or parsing |
| `docs/ENGINEERING.md` | Architecture and what each stage guarantees. Read the relevant section before changing a stage |
| `docs/SYNTAX.md` | Language reference. Update it if you change the language |

## Build and test commands

| Command | Use |
| --- | --- |
| `just build` | Build the compiler |
| `just test` | Build and run all normal tests. Run before every push |
| `just sanitize` | ASan and UBSan. Also run if you touched memory, ownership or codegen |
| `just leak` | Leak checks. Also run if you touched drops, clones, strings, arrays or containers |
| `just fuzz` | Fuzz the compiler with libFuzzer for five minutes; `just fuzz 60` for one. Needs an LLVM clang (see "Fuzzing" in `docs/ENGINEERING.md`) |
| `just fuzz-ir` | Like `just fuzz`, and also checks the emitted IR with `opt`. Slower |
| `just fuzz-replay` | Run the checked-in fuzz inputs once. Also run if you touched `tests/fuzz/` |

Some tests need the LLVM tools `opt` and `llc`. To make missing tools an error, run `NORIA_REQUIRE_LLVM_TOOLS=1 just test`. If you can't run a check, say so. Never report it as passed.

## Code rules

These rules apply to code you add or change. Older code breaks some of them and is being cleaned up separately:

- Don't treat an old violation as permission to add a new one.
- Don't fix old violations unless your issue is a cleanup issue.
- Exception: keep using the existing AST visitors (`AstVisitor`, `AstMutator`), even though they use virtual calls. Replacing them is an architecture decision.

### Types and names

- Make the type say what the value is. If it can't be negative, make it unsigned.
- Use fixed-width integers (`uint32_t`, `int64_t`) instead of plain `int` or `unsigned`. Write them without `std::` and `#include <stdint.h>`, which guarantees the unqualified names. `<cstdint>` only guarantees `std::uint32_t`.
- Use signed types when negative values are valid. For example, Noria's `i32` is signed.
- Use `size_t` only for sizes, counts and container indexes. Write it without `std::` and `#include <stddef.h>`, which guarantees the unqualified name. `<cstddef>` only guarantees `std::size_t`.
- Watch for unsigned underflow: `size() - 1` is a huge number when the container is empty.
- Choose descriptive names that are still short enough to type: `fieldIndex`, not `fi` or `indexOfTheFieldInsideTheStruct`.

### Performance

Avoid these code smells. If you need an exception, explain why in a short comment.

1. **Unnecessary heap allocations.** Be wary of node-based containers such as `std::list`, `std::map` and `std::unordered_map`. See [Choosing a container](#choosing-a-container).
2. **Owning raw pointers.** Use `std::unique_ptr` for ownership, with no manual `new` or `delete`. To refer to something you don't own, use a reference, or a raw pointer if it can be null.
3. **`std::shared_ptr`.** Prefer one clear owner with `std::unique_ptr`. Shared ownership has to earn its place.
4. **Runtime polymorphism.** Prefer `std::variant` or templates over new virtual class hierarchies.
5. **Unnecessary branches in hot code.** Remove them where the result is still clear. Never remove a safety or error check to save a branch.
6. **Unpredictable branches in hot code.** Predictable branches are much cheaper. Mark rare paths, such as error handling, with `[[unlikely]]`. If you don't know which side is rare, don't annotate.
7. **Calls that can't be inlined in hot code,** such as virtual calls, function pointers and `std::function`.

"Hot code" runs many times per compilation, such as per token, per AST node or per lookup. Outside hot code, prefer the simplest readable version. Don't claim a speedup you haven't measured.

### Choosing a container

There is no fixed replacement for `std::unordered_map`. Choose case by case:

| Use | When |
| --- | --- |
| `std::vector` | The data is small, the keys are dense indexes, or you mostly iterate. Try this first when practical |
| `noria::HashTable` (`include/noria/HashTable.hpp`) | You look things up by key and don't hold references into the table while inserting |
| `std::unordered_map` | You hold pointers or references to elements while inserting more |

When they grow, `std::vector` and `noria::HashTable` move their elements, which invalidates all pointers, references and iterators into them. `std::unordered_map` keeps pointers and references valid, but a rehash still invalidates its **iterators**.

Never let the iteration order of a hash container affect compiler output. Output must be deterministic, so sort first.

## Testing

**More passing tests is not a good thing.** We want meaningful tests, not a bigger number. A test that can't catch a real bug is worse than no test: it costs time to run and maintain, and makes the code look safer than it is. Never report the number of tests you added as an achievement.

**Write the key tests first**, then use them as the basis for your change. They should fail before the change, for the reason you expect.

- Add a small number of meaningful tests that pin the exact behaviour you are changing.
- **The check for every test: if your change were removed, would this test fail?** If not, don't add it.
- Don't add tautologies, or several tests for the same behaviour.
- A pure refactor usually needs no new tests. The existing ones must still pass.

**All tests must pass when you finish.** Never delete, skip or weaken a test to get it passing. If you think an existing test is wrong, ask Matt. The one exception is an accurate test that fails only because of a handoff: leave it failing and report it.

If you add or remove a `.noria` file in `examples/basic/`, `examples/invalid/` or `examples/invalid_syntax/`, update the program counts in `docs/README.md` and `docs/ENGINEERING.md`. `just test` fails if they don't match.

## Before you say you are done

- [ ] The change does what the issue asks, and nothing unrelated.
- [ ] `just test` passes, plus `just sanitize` and `just leak` where they apply.
- [ ] Every new test would fail without your change.
- [ ] Docs are updated if behaviour changed.
- [ ] Your summary lists any handoffs, failing tests and checks you could not run.
