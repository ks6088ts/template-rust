# AGENTS.md

Context for AI coding agents. Keep this file short: it holds the map, the
invariants, and the recipes. Details are in [docs/](docs/index.md).

## Purpose

`template-rust` is a template repository for Rust command-line applications. The
`greet` command is only an example. The value is in the structure around it:
quality gates, security scanning, containers, and releases. Prefer simple,
widely adopted, stable solutions, because every project created from the template
inherits them.

## Map

| Path | Role |
| --- | --- |
| `src/main.rs` | parse arguments, initialize logging, map errors to exit codes; nothing else |
| `src/lib.rs` | `run()` dispatches subcommands |
| `src/cli.rs` | clap definitions |
| `src/commands/` | one module per subcommand |
| `src/error.rs` | typed library errors |
| `tests/cli.rs` | end-to-end tests of the compiled binary |
| `Makefile` | every check; CI calls the same targets |
| `.config/tools.env` | versions of development and CI tools |
| `.github/actions/install-tools/` | installs those tools in CI |
| `.github/workflows/` | see [CI/CD](docs/ci-cd.md) |
| `scripts/` | release version stamping and the documentation check |

## Commands

```shell
make format          # format code
make check           # all static checks
make test            # unit, CLI, and doc tests
make ci-test         # check, test, and release build; run before finishing
make help            # list all targets
```

If a tool is missing, run `make install-tools`. If the wrong Rust version is used,
check whether `RUSTUP_TOOLCHAIN` overrides `rust-toolchain.toml`. Shims of version
managers such as mise can set it even after `unset`.

## Invariants

Code:

- stdout carries only command output. Logs and errors go to stderr.
- Exit codes are 0 for success, 1 for runtime errors, and 2 for usage errors. A
  closed pipe counts as success.
- Library code returns `template_rust::Error`. Only `src/main.rs` uses `anyhow`.
- Commands write to the injected `impl Write`, never with `print!`.
- No `unsafe`, and no `unwrap` outside tests. Public items need documentation.
- Code must compile with the MSRV (`rust-version` in `Cargo.toml`), not only with
  the pinned toolchain.

Build and CI:

- Cargo commands use `--locked`, and `Cargo.lock` is committed.
- Put new checks in a `make` target and call that target from CI.
- Tool versions are set only in `.config/tools.env`.
- Actions are pinned to a full commit SHA with a version comment, and base images
  to a digest.
- Workflows set `permissions: {}` and grant the minimum per job. Checkouts use
  `persist-credentials: false`. Pass `${{ }}` values to scripts through `env`.
- Release workflows do not use caches.
- Every job in `ci.yaml` is listed in `needs` of `ci-ok`.
- The release tag is the only source of the version. Do not bump `Cargo.toml` for
  a release.

## Recipes

| Change | Steps | Verify |
| --- | --- | --- |
| Add a subcommand | [Adding a subcommand](docs/cli.md#adding-a-subcommand) | `make ci-test` |
| Add or update a crate | edit `Cargo.toml`, run `cargo update -p <crate>`, review new licenses in `deny.toml` | `make ci-test`, `make test-msrv` |
| Update Rust, tools, or images | [Maintenance](docs/using-this-template.md#maintenance) | `make ci-test`, `make ci-test-docker` |
| Change `.github/` | [CI/CD](docs/ci-cd.md) | `make lint-workflows` |
| Change `Dockerfile` | [Container image](docs/container.md) | `make ci-test-docker` |
| Fix a security finding | update the dependency or digest; see [Security gates](docs/ci-cd.md#security-gates) | `make deny`, `make scan-fs` |

## Do not

- Weaken a lint, scan, or coverage threshold to make a check pass. Fix the cause,
  or add a narrow exception with a reason.
- Push tags or run `make release-tag` unless the user asks for a release. See
  [Releasing](docs/release.md).
- Edit `Cargo.lock` by hand.

## Maintaining this knowledge

Update the documentation in the same change as the code:

- why something is the way it is: [Design notes](docs/design.md)
- how to do something: the matching page in [docs/](docs/index.md)
- a rule that every change must follow: this file
- overview and links only: [README.md](README.md)

Link instead of repeating, and do not write version numbers in the text.
`make docs-check` verifies links, headings, and `make` targets. `CLAUDE.md` only
imports this file, so never edit it.
