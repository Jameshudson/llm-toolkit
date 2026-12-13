# syntax=docker/dockerfile:1
#
# llm-toolkit python image — base + Python + uv. Build:
#   docker build -f images/python/Dockerfile --build-arg BASE_REF=llm-toolkit:base -t llm-toolkit:python .

ARG BASE_REF=llm-toolkit:base
FROM ${BASE_REF}

USER root

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      python3 \
      python3-dev \
      python3-pip \
      python3-venv \
 && rm -rf /var/lib/apt/lists/*

# uv is a single static binary on PyPI; pin it for reproducibility.
# renovate: datasource=pypi depName=uv
ARG UV_VERSION=0.13.15
RUN pip3 install --break-system-packages "uv==${UV_VERSION}" \
 && uv --version \
 && python3 --version

USER dev
