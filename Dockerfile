FROM rust:1.100.0-trixie@sha256:e84068000361bf3d4a5ba2b7647f62893528b1eb9f847d7a23b493f5ce8ea254 AS build

WORKDIR /usr/src/app

COPY Cargo.toml Cargo.lock rust-toolchain.toml ./
COPY src ./src

RUN --mount=type=cache,target=/usr/local/cargo/registry,sharing=locked \
    --mount=type=cache,target=/usr/src/app/target,sharing=locked \
    cargo build --release --locked --bin template-rust \
    && install -D -m 0755 target/release/template-rust /out/template-rust

# Distroless: glibc and CA certificates only; no shell or package manager.
FROM gcr.io/distroless/cc-debian13:nonroot@sha256:46bae1955087b0be4992274c775bbc94896c664fad4a45c0ab0cbbb6d4cf47ea AS runtime

COPY --from=build /out/template-rust /usr/local/bin/template-rust

# Numeric IDs of distroless `nonroot`, so runtimes can verify a non-root user.
USER 65532:65532

ENTRYPOINT ["/usr/local/bin/template-rust"]
CMD ["--help"]
