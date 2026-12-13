# syntax=docker/dockerfile:1
#
# llm-toolkit opencode image — base + OpenCode (agent layer). Build:
#   docker build -f images/opencode/Dockerfile --build-arg BASE_REF=llm-toolkit:base -t llm-toolkit:opencode .
#
# OpenCode v2 is a self-contained native binary: no Node runtime is required.
# Consumers that need npx-based MCP servers should derive from :node instead.

ARG BASE_REF=llm-toolkit:base
FROM ${BASE_REF}

USER root

# OpenCode v2 ships as a native binary; there is no 2.x on npm. Track the plain
# vX.Y.Z release tags — extractVersion filters the repo's other release lines
# (vscode-v*, process-daemon-v*, cli-rs-v*), which semver-coerced would accept.
# renovate: datasource=github-releases depName=anomalyco/opencode extractVersion=^v(?<version>\d+\.\d+\.\d+)$
ARG OPENCODE_VERSION=2.5.1

# Match the official packaging: use the baseline x64 build (like the Homebrew
# formula) so the image also runs on x86 hosts without AVX2.
ARG TARGETARCH
RUN set -eux; \
    case "${TARGETARCH:-$(dpkg --print-architecture)}" in \
      amd64) asset="opencode-linux-x64-baseline.tar.gz" ;; \
      arm64) asset="opencode-linux-arm64.tar.gz" ;; \
      *) echo "unsupported architecture: ${TARGETARCH:-unknown}" >&2; exit 1 ;; \
    esac; \
    base="https://github.com/anomalyco/opencode/releases/download/v${OPENCODE_VERSION}"; \
    curl -fsSL -o "/tmp/${asset}" "${base}/${asset}"; \
    curl -fsSL -o /tmp/SHA256SUMS "${base}/SHA256SUMS"; \
    ( cd /tmp && grep " ${asset}\$" SHA256SUMS | sha256sum -c - ); \
    tar -xzf "/tmp/${asset}" -C /usr/local/bin opencode; \
    rm -f "/tmp/${asset}" /tmp/SHA256SUMS; \
    opencode --version; \
    chown -R dev:dev /home/dev

# Agent-specific hook: seed config into the writable config dir.
COPY images/opencode/entrypoint.d/ /etc/llm-toolkit/entrypoint.d/
RUN chmod +x /etc/llm-toolkit/entrypoint.d/*.sh

USER dev
CMD ["opencode"]
