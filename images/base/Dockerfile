# syntax=docker/dockerfile:1
#
# llm-toolkit base image — shared development toolchain. No language runtime,
# no harness. Language images build FROM this; agent images do too.
#
# Build:
#   docker build -f images/base/Dockerfile -t llm-toolkit:base .
#
# The container runs as an unprivileged `dev` user (UID/GID 1000 by default,
# override with USER_UID/USER_GID). `dev` has passwordless sudo for hooks and
# ad-hoc installs.

FROM debian:bookworm-slim

ARG USER_UID=1000
ARG USER_GID=1000

ENV DEBIAN_FRONTEND=noninteractive
ENV LANG=C.UTF-8

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      bash \
      build-essential \
      ca-certificates \
      curl \
      fd-find \
      git \
      jq \
      less \
      libssl-dev \
      libstdc++6 \
      ncurses-term \
      openssh-client \
      pkg-config \
      ripgrep \
      sudo \
      tar \
      unzip \
      xz-utils \
      zlib1g-dev \
 && rm -rf /var/lib/apt/lists/* \
 && ln -sf /usr/bin/fdfind /usr/local/bin/fd \
 && groupadd --gid "${USER_GID}" dev \
 && useradd --uid "${USER_UID}" --gid "${USER_GID}" \
      --create-home --shell /bin/bash dev \
 && printf 'dev ALL=(ALL) NOPASSWD:ALL\n' > /etc/sudoers.d/dev \
 && chmod 0440 /etc/sudoers.d/dev \
 && mkdir -p /workspace \
 && chown dev:dev /workspace

# Generic entrypoint: workspace + SSH prep, then hooks, then exec.
COPY images/base/entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

# Clipboard bridge: TUIs shell out to xclip/xsel/wl-copy, but the container has
# no display server. These symlinks point at one OSC 52 shim that forwards
# copies to the host terminal's clipboard.
COPY images/base/clip/llm-clip /usr/local/bin/llm-clip
RUN chmod +x /usr/local/bin/llm-clip \
 && for n in xclip xsel wl-copy wl-paste; do ln -sf llm-clip "/usr/local/bin/$n"; done

ENV HOME=/home/dev
USER dev
WORKDIR /workspace
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["bash"]
