# Repository settings

GitHub does not copy rulesets or security settings to a new repository. The workflow files only run checks; the settings below make those checks mandatory.

## Branch ruleset

Add a branch ruleset under **Settings > Rules > Rulesets**. Set it to **Active** and target `main`, the only protected branch.

| Rule | Value |
| --- | --- |
| Restrict deletions | On |
| Block force pushes | On |
| Require a pull request before merging | On, with one approval, dismissed by new commits, and resolved conversations |
| Allowed merge method | Squash |
| Require linear history | On |
| Require status checks to pass | `quality` and `stack`, from GitHub Actions |
| Require branches to be up to date before merging | On |

The required check names are the job names in [`ci.yml`](../.github/workflows/ci.yml). Renaming a job, or adding a matrix to it, changes the name that GitHub reports, and pull requests then wait for a check that never arrives. Update the ruleset in the same change.

Leave the job in [`security.yml`](../.github/workflows/security.yml) out of the ruleset. It scans Compose files for misconfigurations every week and on Compose changes.

Under **Settings > General > Pull Requests**, allow squash merging only and delete head branches automatically.

## Security settings

Under **Settings > Advanced Security**, enable:

- private vulnerability reporting, which [SECURITY.md](../SECURITY.md) tells reporters to use;
- secret scanning and push protection, where your plan includes them. The gitleaks checks in the hooks and CI still run without them.

Dependabot reads [`dependabot.yml`](../.github/dependabot.yml) from the default branch, so changes to it take effect only after they reach `main`.

## License

This repository is under [MIT](../LICENSE), whose notice comes from the template and must stay. `schola-portal-api` and `schola-portal-web` use `AGPL-3.0-or-later`.
