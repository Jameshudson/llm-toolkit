# syntax=docker/dockerfile:1
#
# llm-toolkit go image — base + Go. Build:
#   docker build -f images/go/Dockerfile --build-arg BASE_REF=llm-toolkit:base -t llm-toolkit:go .

ARG GO_IMAGE=golang:1.24-bookworm
ARG BASE_REF=llm-toolkit:base

FROM ${GO_IMAGE} AS go
FROM ${BASE_REF}

USER root

COPY --from=go /usr/local/go /usr/local/go
ENV PATH=/usr/local/go/bin:$PATH
ENV GOPATH=/home/dev/go
ENV GOTOOLCHAIN=local

RUN go version && mkdir -p /home/dev/go && chown -R dev:dev /home/dev/go

USER dev
