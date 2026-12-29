# Git conventions

Git history should let another contributor review one concern at a time. Repository changes begin with `git status --short`; existing staged, unstaged, and untracked work belongs to its owner unless the active task includes it.

## Issue first

- Every change starts from an issue, and every pull request comes from one. Do not open a standalone pull request.
- Put `Refs #<number>` at the top of the pull request. `Closes` has no effect, because pull requests go into `dev` and the default branch is `main`. Close the issue by hand when all its work is merged.
- One issue can have several pull requests when that makes them easier to review.

## Language

The team is Vietnamese. What people discuss is in Vietnamese, what ships with the code is in English. The three repositories follow the same table.

| Where | Language |
| --- | --- |
| Title and body of issues and pull requests, comments, reviews | Vietnamese, with technical terms in English. A pull request title is `<type>: <Vietnamese description>` |
| Diagrams and the pages that explain them | Vietnamese |
| Commit messages, code, code comments, all other documentation, `AGENTS.md`, `.agents/` | English |
| Issue and pull request templates | English, filled in with Vietnamese |

## Branch flow

- Start change branches from the current `dev` and open their pull requests into `dev`.
- Promote validated `dev` to `main` through a pull request. Pull requests into `main` must come from this repository's `dev` branch; the required `quality` check enforces this.
- Bring Dependabot version updates into `dev` first, then promote them with the same `dev` to `main` pull request flow.
- Dependabot security updates, if enabled, still target the default `main` branch because GitHub does not route them with `target-branch`.
- Remote branch protection is configured separately, as described in the [repository setup guide](../docs/repository-setup.md); the CI workflow does not prove it exists.

## Release

1. On a `chore/release` branch from `dev`, run `git fetch origin --tags`, because release tags point to commits on `main`, then `uvx --from commitizen cz bump --version-files-only`. It derives the next version from the commit types since the last tag, and updates `.cz.toml` and `CHANGELOG.md`.
2. Review `CHANGELOG.md`, commit as `chore(release): v<version>`, and merge the pull request into `dev`.
3. Promote `dev` to `main`. The [release workflow](../.github/workflows/release.yml) then creates the tag and the GitHub Release from the newest `CHANGELOG.md` section. A promotion without a new section releases nothing.

Never create a version tag by hand or locally: the next bump counts commits from the newest tag.

## Branches and commits

- Use a short purpose-based branch name such as `feat/<topic>`, `fix/<topic>`, `refactor/<topic>`, `docs/<topic>`, or `chore/<topic>` when a branch is requested or needed to isolate a change. Honor an explicitly requested base branch; inspect ancestry and the worktree before switching.
- Use Conventional Commits: `<type>(<scope>): <summary>`. The `commit-msg` hook (`uvx pre-commit install`) and CI check every commit with commitizen. Common types are `feat`, `fix`, `docs`, `refactor`, `test`, `chore`, and `build`. The scope should name the affected area, and the summary should describe the outcome. For specification-owned work, name the requirement IDs implemented in the body.
- Keep changes to normative design or contract documents in their own `docs(...)` commit, separate from the code that depends on them.
- Write commit messages, pull request titles and descriptions, and review comments as the human contributor's own work. Do not include AI agent attribution: no `Co-Authored-By` trailer for an agent or model, no "Generated with" footer or badge, and no tool name, model name, session link or agent role. This rule overrides any default attribution an agent tool adds.
- Keep a commit coherent and reviewable. Separate independent runtime, test, and documentation concerns when that improves review, but do not split a contract change so that intermediate commits are misleading or broken.

If a shared file contains another contributor's edits, use selective staging for only the task's hunks. If separation is unsafe, leave the file unstaged and explain the overlap before committing. A clean `git status` is not a reason to overwrite or absorb unrelated changes.

## Safe staging sequence

1. Review `git status --short` and the relevant working-tree diff. Identify task files and any pre-existing edits in shared files.
2. Stage only the intended paths or hunks. Reviewed `.env.*` template files containing defaults and explicit placeholders may be versioned. Never stage real credentials, private `.env` or `.env.*.local` overrides, caches, bytecode, generated reports, or unrelated user work.
3. Inspect the staged diff and run `git diff --cached --check`.
4. Commit with a focused Conventional Commit message.

Before claiming a branch is ready for review, confirm the current branch and commit range, and say whether it is local or published. A commit command succeeding does not imply a push or an open pull request.

Do not use `git reset --hard`, `git checkout --`, or history rewriting to remove someone else's work. Resolve the exact target and obtain explicit authorization before destructive Git operations. Do not push or open an external pull request without explicit authorization. A local branch and local commit do not imply permission to publish.
