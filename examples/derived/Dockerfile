# syntax=docker/dockerfile:1
#
# Example consumer: extend the OpenCode layer with an extra tool and a start
# hook. Build with the example directory as the context:
#
#   docker build -f examples/derived/Dockerfile -t my-agent examples/derived
#   docker run --rm -it -v "$PWD:/workspace" -e OPENROUTER_API_KEY my-agent
#
# Pin a released tag in real projects (e.g. :opencode-0.2.0 or the -sha- tag)
# instead of the floating :opencode used here.

ARG LLM_IMAGE=ghcr.io/jameshudson/llm-toolkit:opencode
FROM ${LLM_IMAGE}

# The base image ends as the unprivileged `dev` user; switch back for installs.
USER root

RUN apt-get update \
 && apt-get install -y --no-install-recommends postgresql-client \
 && rm -rf /var/lib/apt/lists/*

# The opencode image copies /opt/opencode-config into ~/.config/opencode on
# start; drop project defaults there.
COPY config/opencode.jsonc /opt/opencode-config/opencode.jsonc

# Hooks run in name order before the container's command. Keep them idempotent;
# use sudo inside a hook if it needs root.
COPY hooks/20-project.sh /etc/llm-toolkit/entrypoint.d/20-project.sh
RUN chmod +x /etc/llm-toolkit/entrypoint.d/20-project.sh

USER dev
