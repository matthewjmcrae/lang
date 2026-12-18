# Contributing

## Keep the history visible

Large changes must not be squash-merged into a single commit. A single commit of tens of thousands of lines hides how the work progressed, makes `git blame` and `git bisect` far less useful, and undermines any authorship or design note that relies on readable history.

### Rules

- **Do not squash-merge large changes.** As a rule of thumb, anything over a few hundred changed lines, or anything made of several logical steps, keeps its individual commits.
- **Prefer a merge commit (or rebase-merge) for large PRs** so the granular commits land on `main`. The merge commit links the PR (`Merge pull request #N`), so the progression can be followed from either direction.
- **Squash-merging is fine for small, single-purpose PRs**, such as a typo, a one-line fix, or a docs tweak. If you squash, the commit message must reference the PR number.
- **Write commits as logical steps.** Each commit should build and pass the tests where practical, and its message should say why the change was made, not only what changed.
- **Don't rewrite history on `main`.** Tidy a branch with a rebase before review, not after merge.

### Why

Readable history is how reviewers, and future maintainers, follow the reasoning behind a change. The project's design and authorship notes assume `git log` shows that progression.
