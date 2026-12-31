# CI/CD

## Workflows

| Workflow | Trigger | Purpose |
| --- | --- | --- |
| [`ci.yaml`](../.github/workflows/ci.yaml) | push to `main`, PRs | lint (fmt, Clippy, rustdoc, typos, machete, Markdown references, actionlint, zizmor), release build, tests on 3 OSes, MSRV, coverage; `ci-ok` aggregates all jobs |
| [`security.yaml`](../.github/workflows/security.yaml) | push, PRs, weekly | `policy` (licenses, sources, secrets, misconfigurations) and `vulnerabilities` (advisories, yanked crates, CVEs) |
| [`codeql.yaml`](../.github/workflows/codeql.yaml) | push, PRs, weekly | CodeQL for Rust and GitHub Actions |
| [`dependency-review.yaml`](../.github/workflows/dependency-review.yaml) | PRs | blocks newly added vulnerable dependencies |
| [`scorecard.yaml`](../.github/workflows/scorecard.yaml) | push, weekly | OpenSSF Scorecard |
| [`docker.yaml`](../.github/workflows/docker.yaml) | push, PRs, weekly, called on release | image lint, build, test, and scan; on release, multi-arch push with SBOM and provenance |
| [`release.yaml`](../.github/workflows/release.yaml) | push of a `vX.Y.Z` tag, manual | validates the tag, builds binaries and an SBOM, publishes images, then publishes the GitHub release with checksums and attestations (see [Releasing](release.md)) |

All workflows default to `permissions: {}` and grant the minimum per job. They
pin every action to a full commit SHA, check out code without persisting
credentials, and pass zizmor's audits.

Workflows install tools through the
[`install-tools`](../.github/actions/install-tools/action.yml) composite action,
which reads the versions from [`.config/tools.env`](../.config/tools.env).

## Security gates

| Check | Pull request | `main`, weekly | Release |
| --- | --- | --- | --- |
| Licenses, bans, sources, secrets, misconfigurations | fails | fails | - |
| Vulnerable dependencies added by the pull request | fails | - | - |
| Advisories, yanked crates, repository CVEs | warns | fails | - |
| Fixable HIGH/CRITICAL image CVEs | warns | fails | fails |

Findings that can appear without a code change only warn on pull requests.
Otherwise one new advisory blocks every pull request, including those that fix a
different finding. A red run on `main` or in the weekly schedule means that a
dependency or base image needs an update.

## Repository settings

- Recommended: a tag ruleset for `refs/tags/v*` that restricts creation to
  maintainers and blocks updates and deletion, so release tags cannot be moved.
  Also enable [immutable releases](https://docs.github.com/en/code-security/supply-chain-security/understanding-your-software-supply-chain/immutable-releases).
- Optional Docker Hub publishing: create a repository named after the GitHub
  repository and [an access token](https://app.docker.com/settings/personal-access-tokens/create),
  then set both secrets:

  ```shell
  gh secret set DOCKERHUB_USERNAME --body "$DOCKERHUB_USERNAME"
  gh secret set DOCKERHUB_TOKEN --body "$DOCKERHUB_TOKEN"
  ```

  Setting only one of them fails the release. Publishing to two registries is
  not atomic.
- Recommended: protect `main` with a ruleset that requires pull requests, squash
  merges (so pull request titles become the Conventional Commit messages), and
  these status checks. Without required checks, a failing pull request can be
  merged.

  ```shell
  gh api --method POST repos/<owner>/<repo>/rulesets --input - <<'JSON'
  {
    "name": "main-protection",
    "target": "branch",
    "enforcement": "active",
    "conditions": { "ref_name": { "include": ["~DEFAULT_BRANCH"], "exclude": [] } },
    "rules": [
      { "type": "deletion" },
      { "type": "non_fast_forward" },
      { "type": "required_linear_history" },
      {
        "type": "pull_request",
        "parameters": {
          "allowed_merge_methods": ["squash"],
          "dismiss_stale_reviews_on_push": true,
          "require_code_owner_review": false,
          "require_last_push_approval": false,
          "required_approving_review_count": 0,
          "required_review_thread_resolution": true
        }
      },
      {
        "type": "required_status_checks",
        "parameters": {
          "strict_required_status_checks_policy": true,
          "required_status_checks": [
            { "context": "ci-ok" },
            { "context": "policy" },
            { "context": "check" },
            { "context": "dependency-review" },
            { "context": "analyze (actions)" },
            { "context": "analyze (rust)" }
          ]
        }
      }
    ]
  }
  JSON
  ```

  To change an existing ruleset, use `--method PUT` with
  `repos/<owner>/<repo>/rulesets/<id>`. Raise `required_approving_review_count`
  when the project has more than one maintainer.
- Create the label that [`.github/release.yml`](../.github/release.yml) uses for
  breaking changes. The other labels exist by default or are created by
  Dependabot.

  ```shell
  gh label create breaking-change --color B60205 --description "Breaking change"
  ```
- CodeQL and Scorecard upload SARIF to code scanning, which private
  repositories need GitHub Advanced Security for.
