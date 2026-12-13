# syntax=docker/dockerfile:1
#
# llm-toolkit rust image — base + Rust (rustup, minimal profile). Build:
#   docker build -f images/rust/Dockerfile --build-arg BASE_REF=llm-toolkit:base -t llm-toolkit:rust .

ARG BASE_REF=llm-toolkit:base
FROM ${BASE_REF}

# rustup installs into the unprivileged user's home, so the toolchain stays
# writable for `rustup component add` etc.
ENV PATH=/home/dev/.cargo/bin:$PATH

# renovate: datasource=github-tags depName=rust-lang/rust extractVersion=^(?<version>\d+\.\d+\.\d+)$
ARG RUST_VERSION=1.100.1

RUN curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs \
      | sh -s -- -y --profile minimal --default-toolchain "${RUST_VERSION}" \
 && rustc --version \
 && cargo --version
