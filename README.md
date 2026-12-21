# ci-workflows

[![self-test](https://github.com/bastian-red/ci-workflows/actions/workflows/self-test.yml/badge.svg)](https://github.com/bastian-red/ci-workflows/actions/workflows/self-test.yml)

Reusable GitHub Actions workflows, a shared pre-commit hook and Dependabot templates for my Python and pnpm repos. One place to fix CI, instead of a dozen copies drifting apart.

| Piece | What it does |
|---|---|
| [`python-ci.yml`](.github/workflows/python-ci.yml) | ruff (and optionally `ruff format --check`), mypy, an optional extra check such as an eval, and pytest on a version matrix |
| [`node-ci.yml`](.github/workflows/node-ci.yml) | pnpm or npm install from the lockfile, then lint, typecheck, test and build on Node 24 |
| [`gitleaks.yml`](.github/workflows/gitleaks.yml) | gitleaks CLI over the **full** git history, pinned by version and SHA256 |
| [`hooks/pre-commit`](hooks/pre-commit) | gate tests, then gitleaks on the staged changes |
| [`templates/`](templates/) | caller workflows and Dependabot configs to copy into a repo |
| [`.gitleaks.toml`](.gitleaks.toml) | default rules plus an allowlist for lockfile integrity hashes |

## Use it

```yaml
# .github/workflows/ci.yml
name: CI
on:
  push:
    branches: [main]
  pull_request:
permissions:
  contents: read
jobs:
  python:
    uses: bastian-red/ci-workflows/.github/workflows/python-ci.yml@<sha> # v1.1.0
    with:
      mypy-targets: scanner
      python-versions: '["3.10", "3.11", "3.12", "3.13"]'
  secrets:
    uses: bastian-red/ci-workflows/.github/workflows/gitleaks.yml@<sha> # v1.1.0
```

Pin the commit SHA of a release tag, never a branch or a bare tag:
```bash
git ls-remote https://github.com/bastian-red/ci-workflows refs/tags/v1.1.0
```
Dependabot's `github-actions` updater (in both templates) then proposes new SHAs as releases come out.

### python-ci inputs
| Input | Default | |
|---|---|---|
| `working-directory` | `.` | project directory inside the repo |
| `python-versions` | `["3.10", "3.11", "3.12", "3.13"]` | JSON list for the test matrix |
| `lint-python` | `3.13` | version for the lint job |
| `install` | `pip install -e ".[dev]"` | installs the project with ruff, mypy and pytest |
| `ruff-format` | `false` | also run `ruff format --check` |
| `mypy-targets` | empty (skip) | paths for mypy |
| `pytest-args` | empty | extra pytest arguments |
| `extra-check` | empty (skip) | command after lint, such as an eval with a threshold |

### node-ci inputs
| Input | Default |
|---|---|
| `working-directory` | `.` |
| `package-manager` | `pnpm` (or `npm`) |
| `node-version` | `24` |
| `install` | `pnpm install --frozen-lockfile` |
| `lint` / `typecheck` / `test` | `pnpm lint` / `pnpm typecheck` / `pnpm test` |
| `build` | empty (skip) |

An empty command skips its step. The pnpm version comes from `packageManager` in `package.json`. For npm, pass the npm commands too:
```yaml
    with:
      package-manager: npm
      install: npm ci
      lint: npm run lint
      typecheck: npm run typecheck
      test: npm test
```

### gitleaks inputs
`version` and `sha256` (of `gitleaks_<version>_linux_x64.tar.gz`, from the release's `checksums.txt`). A `.gitleaks.toml` at the caller's root is used automatically.

Why not `gitleaks-action`: it scans `<first pushed commit>^..HEAD`, which fails with "unknown revision" on a push that contains the root commit, the first push of every new repo.

## Pre-commit hook
```bash
mkdir -p .githooks
curl -sSfL -o .githooks/pre-commit https://raw.githubusercontent.com/bastian-red/ci-workflows/<sha>/hooks/pre-commit
chmod +x .githooks/pre-commit
git config core.hooksPath .githooks
```
The gate is `pytest -q` (from `.venv` when present) in a Python project, or whatever `git config hooks.gate "<command>"` says (`none` skips it). Then `gitleaks git --pre-commit --staged` blocks any staged secret. gitleaks must be on `PATH` or in `~/.local/bin`.

## How this repo tests itself
[`self-test.yml`](.github/workflows/self-test.yml) runs on every push, every pull request and weekly:
- [`scripts/check-pins.sh`](scripts/check-pins.sh) fails on any action not pinned to a 40-character SHA with a version comment, or on gitleaks checksums that disagree;
- actionlint (pinned by checksum) and shellcheck;
- [`scripts/test-hook.sh`](scripts/test-hook.sh) runs the hook in a throwaway repo: a clean commit passes, a commit with a token generated at run time is blocked, and a failing gate blocks;
- the three reusable workflows run against [`fixtures/`](fixtures/).

## License
[MIT](LICENSE)
