# syntax=docker/dockerfile:1
#
# llm-toolkit node image — base + Node 24. Build:
#   docker build -f images/node/Dockerfile --build-arg BASE_REF=llm-toolkit:base -t llm-toolkit:node .

ARG NODE_IMAGE=node:24-bookworm-slim
ARG BASE_REF=llm-toolkit:base

FROM ${NODE_IMAGE} AS node
FROM ${BASE_REF}

USER root

# Bring in Node (and npm) from the official image — same Debian bookworm
# userspace, so the binaries run as-is.
COPY --from=node /usr/local /usr/local

# Let the unprivileged user install global packages without sudo.
RUN node --version && npm --version \
 && mkdir -p /home/dev/.npm-global \
 && chown dev:dev /home/dev/.npm-global

ENV NPM_CONFIG_PREFIX=/home/dev/.npm-global
ENV PATH=/home/dev/.npm-global/bin:$PATH

USER dev
