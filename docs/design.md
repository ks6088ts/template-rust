# Design notes

This page records the decisions behind the template so that derived projects
can tell which parts are deliberate and which are examples.

## Application structure

- **Thin binary, testable library.** `src/main.rs` only parses arguments,
  initializes logging, and maps errors to exit codes. All behavior lives in
  the library and writes to an injected `impl Write`, so unit tests do not
  need to spawn processes. `tests/cli.rs` covers the process boundary: exit
  codes, stdout and stderr separation, and environment variables.
- **Errors.** The library exposes a `#[non_exhaustive]` `thiserror` enum, so
  callers can match on failures. The binary wraps the enum in `anyhow` to add
  context and print the full cause chain (`{:#}`) on stderr.
- **Exit codes.** Exit code 0 means success, 1 a runtime error, and 2 a usage
  error (clap's convention). A `BrokenPipe` error is treated as success because
  the downstream reader has stopped. Rust ignores `SIGPIPE`, so without this
  check `template-rust ... | head` would report an error.
- **Output channels.** stdout carries only command output, and logs go to
  stderr through `tracing`. `-v`/`-q` select the level, and `RUST_LOG`
  overrides them for fine-grained filtering.
- **clap_complete writes in memory.** clap_complete panics on write errors, so
  the completion script is rendered into a buffer first, and I/O errors surface
  as regular errors.

## Quality gates

- `[lints]` in `Cargo.toml` applies the same rules everywhere:
  `unsafe_code = "forbid"`, `missing_docs`, Clippy `pedantic`, and a ban on
  `unwrap`, `dbg!`, and `print!` outside tests. `clippy.toml` relaxes these
  rules for tests.
- Every gate runs from a `make` target, and CI calls the same targets, so local
  and CI results match. Tool versions live only in `.config/tools.env`, because
  versions repeated in the `Makefile` and the workflows drift apart.
- Security scanning runs on a schedule as well as on changes, because new
  advisories appear without code changes. For the same reason these findings
  only warn on pull requests and fail on `main`, in the weekly run, and on
  release. When they failed everywhere, a yanked crate and a base image CVE at
  the same time blocked every update, because each Dependabot pull request fixed
  only one of them. Checks that depend only on the change always fail. See
  [Security gates](ci-cd.md#security-gates).
- `ci-ok` is the only `ci` job to require in a ruleset, so changing the test
  matrix does not change the repository settings.

## Knowledge for AI agents

- `AGENTS.md` is the single entry point, because most coding agents read it.
  `CLAUDE.md` only imports it for Claude Code.
- `AGENTS.md` is loaded into every session, so it stays short: a map, invariants,
  and recipes. Reasons belong on this page and procedures on the other pages in
  `docs/`, which people and agents share. Nothing is maintained twice.
- `make docs-check` fails on broken links, missing headings, and unknown `make`
  targets, so renames cannot silently make the documentation wrong. Version
  numbers are left out of the text because no check can keep them current.

## Choosing stable components

- Only widely adopted crates with conservative MSRVs are used. The pinned
  toolchain is the latest stable patch release, and the MSRV (the first
  release with edition 2024) is tested separately. Cargo's MSRV-aware resolver
  keeps `Cargo.lock` compatible with it.
- Dependabot waits 7 days before proposing new releases, which leaves time for
  regressions and compromised releases to be caught upstream. Manual updates
  follow the same rule.
- Actions are pinned to commit SHAs and base images to digests. Tools are
  installed in CI with checksum verification (`taiki-e/install-action`, or an
  explicit `sha256sum` for actionlint) instead of `curl | sh`.
- Same-repository reusable workflows use the `./` form rather than the newer
  `$/` syntax until actionlint and GitHub Enterprise Server support it.

## Release design

- Releases are started by pushing a `vX.Y.Z` tag, the convention used by most
  Rust CLIs (and tools such as cargo-dist and GoReleaser). The tag is the
  single source of truth for the version: release builds write it into
  `Cargo.toml` and `Cargo.lock` before compiling, so releasing needs no
  version-bump commit and the binary, image, and release always agree.
  The committed `Cargo.toml` version only affects local builds.
- The workflow does not trust the tag blindly. It requires a SemVer name and a
  commit reachable from `main`, so CI does not need to run again and a stray
  tag on a feature branch cannot be released.
  `workflow_dispatch` with an existing tag re-runs a failed release.
- Assets are uploaded to a draft release that is published last. Published
  releases may be immutable, and users never see a release with missing
  assets. Images are pushed before the release is published, so a failed
  image publish also blocks the release.
- Release notes are generated by GitHub from merged pull requests instead of a
  committed changelog, which avoids merge conflicts and a release bot with
  write access.
- The release workflows do not use caches (zizmor `cache-poisoning`). Binaries
  get a `SHA256SUMS` file, and provenance and SBOM attestations. The provenance
  bundle is also a release asset, so downloads can be verified without the
  attestations API. The SBOM is generated in a separate job with read-only
  permissions. Images get
  BuildKit SBOM and provenance plus a GitHub attestation pushed to GHCR.
- Multi-arch images are built under QEMU for simplicity. If build time becomes
  a problem, build each platform on a native runner and merge the manifests.

## References

- [The Cargo Book > Package Layout](https://doc.rust-lang.org/cargo/guide/project-layout.html)
- [The Cargo Book > `[lints]`](https://doc.rust-lang.org/cargo/reference/manifest.html#the-lints-section)
- [Command Line Applications in Rust](https://rust-cli.github.io/book/)
- [clap derive tutorial](https://docs.rs/clap/latest/clap/_derive/_tutorial/index.html)
- [cargo-deny](https://embarkstudios.github.io/cargo-deny/)
- [GitHub > Automatically generated release notes](https://docs.github.com/en/repositories/releasing-projects-on-github/automatically-generated-release-notes)
- [zizmor audits](https://docs.zizmor.sh/audits/)
- [GitHub > Artifact attestations](https://docs.github.com/en/actions/security-for-github-actions/using-artifact-attestations)
- [Docker > Multi-platform image with GitHub Actions](https://docs.docker.com/build/ci/github-actions/multi-platform/)
