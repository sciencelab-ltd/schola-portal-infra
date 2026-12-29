# Contributing

## Set up

Install [Docker with Compose](https://docs.docker.com/compose/install/) and [uv](https://docs.astral.sh/uv/), then install the Git hooks:

```bash
uvx pre-commit install
```

This installs both the `pre-commit` and `commit-msg` hooks. They check YAML syntax, trailing newlines, shell scripts (`shellcheck`), GitHub workflows (`actionlint` and `zizmor`), committed secrets (`gitleaks`), and Conventional Commit messages (`commitizen`).

## Make a change

1. Start from an issue. Open one if it does not exist yet, and agree on the approach there.
2. Branch from the current `dev`, for example `feat/<topic>` or `fix/<topic>`.
3. Use [Conventional Commits](https://www.conventionalcommits.org/): `<type>(<scope>): <summary>`. Name the affected stack or area as the scope; the check also accepts a message without one.
4. Run `scripts/verify.sh`. It validates Compose rendering across all environments, standalone stack files, environment hygiene, and shell syntax. Run `tests/scripts/test-compose.sh --smoke` when changing a stack, an init script or a tunnel route.
5. Open a pull request into `dev` with `Refs #<issue>` at the top. Only `dev` can be merged into `main`.

CI checks every commit message in the pull request, not its title, because pull requests are merged with merge commits. To fix a rejected message, reword the commit on your branch and push again.

The full rules are in the [Git conventions](.agents/git-conventions.md), [Docker Compose conventions](.agents/docker-compose-conventions.md), and [testing guidelines](.agents/testing-guidelines.md). Coding agents start with [AGENTS.md](AGENTS.md).

Commit types decide the next version and the changelog: `feat` and `fix` appear in [CHANGELOG.md](CHANGELOG.md), and `!` after the type marks a breaking change. Maintainers release as described in the [Git conventions](.agents/git-conventions.md#release).

## Report a problem

Use the issue forms for bugs and feature requests. Report vulnerabilities as described in [SECURITY.md](SECURITY.md), never in a public issue.
