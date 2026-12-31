FROM rust:1.100.1-trixie@sha256:d8efef4176c256ac3b3a94cb964ce570e37906df5a818b4e8a0993a886b5932f AS build

WORKDIR /usr/src/app

COPY Cargo.toml Cargo.lock rust-toolchain.toml ./
COPY src ./src

RUN --mount=type=cache,target=/usr/local/cargo/registry,sharing=locked \
    --mount=type=cache,target=/usr/src/app/target,sharing=locked \
    cargo build --release --locked --bin template-rust \
    && install -D -m 0755 target/release/template-rust /out/template-rust

# Distroless: glibc and CA certificates only; no shell or package manager.
FROM gcr.io/distroless/cc-debian13:nonroot@sha256:147226966a55b5d45e282d5c504872f2b0abcc2ef2a3a7eba44f8e175f872bdd AS runtime

COPY --from=build /out/template-rust /usr/local/bin/template-rust

# Numeric IDs of distroless `nonroot`, so runtimes can verify a non-root user.
USER 65532:65532

ENTRYPOINT ["/usr/local/bin/template-rust"]
CMD ["--help"]
