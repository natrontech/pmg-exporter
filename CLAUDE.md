# CLAUDE.md

## Updating Python version and dependencies

When updating to a new Python version or upgrading dependencies, touch all of the following locations:

### 1. Update dependencies in pyproject.toml

Edit [pyproject.toml](pyproject.toml) and bump pinned versions under `dependencies`:

```toml
dependencies = [
    "prometheus-client==0.x.y",
    "proxmoxer==2.x.y",
    "python-dotenv==1.x.y",
    "requests==2.x.y",
]
```

### 2. Update the Python version constraint in pyproject.toml

Edit [pyproject.toml](pyproject.toml) and bump `requires-python`:

```toml
requires-python = ">=3.11"
```

Also update the `classifiers` list to reflect the supported versions:

```toml
classifiers = [
    "Programming Language :: Python :: 3.11",
    ...
]
```

Then run `uv lock` so [uv.lock](uv.lock) matches, and bump `target-version` under `[tool.ruff]` when raising the floor.

### 3. Update hardcoded Python version in workflows and the Dockerfile

- [.github/workflows/release.yml](.github/workflows/release.yml) — `python-version: "3.14"` (setup-uv, used by `uv build`)
- [Dockerfile](Dockerfile) — the `python:<version>-slim@sha256:...` base image, in both stages

[.github/workflows/ci.yml](.github/workflows/ci.yml) and [.github/workflows/bandit.yml](.github/workflows/bandit.yml) let uv pick an interpreter that satisfies `requires-python` — no changes needed.

### 4. Update GitHub Actions versions

All workflow files under [.github/workflows/](.github/workflows/) pin actions by commit SHA with a tag comment, e.g.:

```yaml
uses: actions/checkout@de0fac2e4500dabe0009e67214ff5f5447ce83dd # v6
```

To update, get the latest tag and its commit SHA for each action:

```bash
# Get latest tag
gh release view --repo <owner>/<repo> --json tagName -q '.tagName'

# Get commit SHA for that tag
gh api repos/<owner>/<repo>/commits/<tag> --jq '.sha'
```

Then update the SHA and the tag comment in the workflow file.

**Exception — `slsa-framework/slsa-github-generator`** must be referenced by tag, not SHA (see [upstream docs](https://github.com/slsa-framework/slsa-github-generator/?tab=readme-ov-file#referencing-slsa-builders-and-generators)):

```yaml
uses: slsa-framework/slsa-github-generator/.github/workflows/generator_generic_slsa3.yml@v2.1.0
```

Actions used across the workflows:

| Action | Workflow(s) |
|---|---|
| `actions/checkout` | all |
| `actions/dependency-review-action` | dependency-review.yml |
| `astral-sh/setup-uv` | ci.yml, bandit.yml, release.yml |
| `actions/upload-artifact` | release.yml, scorecard.yml |
| `actions/download-artifact` | release.yml |
| `anchore/sbom-action` | release.yml |
| `docker/build-push-action` | release.yml |
| `docker/login-action` | release.yml |
| `docker/metadata-action` | release.yml |
| `docker/setup-buildx-action` | release.yml |
| `github/codeql-action` | codeql.yml, scorecard.yml |
| `google/osv-scanner-action` | osv-scan.yml |
| `ossf/scorecard-action` | scorecard.yml |
| `sigstore/cosign-installer` | release.yml, release-verification.yml |
| `slsa-framework/slsa-github-generator` | release.yml (**tag only**) |
| `slsa-framework/slsa-verifier` | release-verification.yml |
| `softprops/action-gh-release` | release.yml |

After changing a workflow, run `uv run zizmor .github`.

### 5. Update pre-commit hooks

[.pre-commit-config.yaml](.pre-commit-config.yaml) pins the `rev` of each hook repository. Update all revisions to their latest tags:

```bash
uv run pre-commit autoupdate
```

This updates the `rev` fields for the remote hook repos in [.pre-commit-config.yaml](.pre-commit-config.yaml):
- `pre-commit/pre-commit-hooks`
- `gitleaks/gitleaks`

The Python tools (ruff, pyright, zizmor) run as local hooks through `uv run`, so their versions come from [uv.lock](uv.lock). Update them with:

```bash
uv lock --upgrade
```

### 6. Verify

```bash
uv lock --check
uv sync --locked
uv run pre-commit run --all-files
uv build
```
