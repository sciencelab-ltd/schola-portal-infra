# Contributing

## Set up

Install [Docker with Compose](https://docs.docker.com/compose/install/) and [uv](https://docs.astral.sh/uv/), then install the Git hooks:

```bash
uvx pre-commit install
```

The hooks check the commit message, committed secrets, shell scripts, GitHub workflows, YAML and final newlines. The first commit takes longer because pre-commit builds its environments.

## Make a change

Every change starts from an issue. The pull request comes after it.

1. Open an issue, or take an existing one. Agree there on what to build before writing code.
2. Branch from the current `dev`, for example `feat/<topic>` or `fix/<topic>`.
3. Use [Conventional Commits](https://www.conventionalcommits.org/): `<type>(<scope>): <summary>`. The scope is optional.
4. Run `scripts/verify.sh`. After changing a stack, an init script or a tunnel route, also run `tests/scripts/test-compose.sh --smoke`.
5. Open a pull request into `dev` with `Refs #<issue>` at the top. Only `dev` can be merged into `main`.

Write issues, pull requests and diagrams in Vietnamese, and commits, code and other documentation in English. See the [language table](.agents/git-conventions.md#language).

One issue can have several pull requests. `Closes #<issue>` has no effect on `dev`, because GitHub only follows it on the default branch. Close the issue by hand when it is done.

CI checks every commit message in the pull request, not its title, because pull requests are merged with merge commits. To fix a rejected message, reword the commit and push again.

The full rules are in the [Git conventions](.agents/git-conventions.md), [Docker Compose conventions](.agents/docker-compose-conventions.md), and [testing guidelines](.agents/testing-guidelines.md). Coding agents start with [AGENTS.md](AGENTS.md).

Commit types decide the next version and the changelog: `feat` and `fix` appear in [CHANGELOG.md](CHANGELOG.md), and `!` after the type marks a breaking change. Maintainers release as described in the [Git conventions](.agents/git-conventions.md#release).

## Report a problem

Use the issue forms for bugs and feature requests. Report vulnerabilities as described in [SECURITY.md](SECURITY.md), never in a public issue.
