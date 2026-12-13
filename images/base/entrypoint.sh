#!/usr/bin/env bash
# Entrypoint for the llm-toolkit images.
#
# Generic setup shared by every image: prepare the workspace and SSH agent, run
# any entrypoint hooks, then exec the requested command. Images add their setup
# as a hook under /etc/llm-toolkit/entrypoint.d — base knows nothing about any
# language or agent.
set -euo pipefail

cd /workspace

# The repo often arrives as a bind mount, so git's ownership check can reject
# it.
git config --global --add safe.directory /workspace 2>/dev/null || true

# ~/.ssh is mounted read-only at ~/.ssh-host. Copy it to a writable ~/.ssh and
# drop any host-only IdentityAgent line so ssh falls back to the forwarded
# SSH_AUTH_SOCK.
if [ -d "$HOME/.ssh-host" ]; then
  mkdir -p "$HOME/.ssh"
  cp -a "$HOME/.ssh-host/." "$HOME/.ssh/" 2>/dev/null || true
  chmod 700 "$HOME/.ssh" 2>/dev/null || true
  chmod 600 "$HOME"/.ssh/id_* 2>/dev/null || true
  if [ -f "$HOME/.ssh/config" ]; then
    sed -i '/IdentityAgent/d' "$HOME/.ssh/config"
    sed -i '/\.orbstack/d' "$HOME/.ssh/config"
  fi
fi

# Hooks, in order: image-provided hooks (sorted by name), then an optional
# runtime hook. Each is best-effort and runs as the container user.
for hook in /etc/llm-toolkit/entrypoint.d/*.sh /opt/llm-toolkit/on-start.sh; do
  [ -f "$hook" ] || continue
  echo "llm-toolkit: running $(basename "$hook")" >&2
  bash "$hook" || echo "llm-toolkit: warning: $(basename "$hook") exited nonzero" >&2
done

exec "$@"
