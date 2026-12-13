#!/usr/bin/env bash
# OpenCode setup hook — runs before the agent starts.
#
# Seeds the read-only config into the writable config dir: /opt/opencode-config
# is mounted from the host, but opencode writes files into ~/.config/opencode
# (e.g. a .gitignore), so that dir must be writable.
set -e

if [ -d /opt/opencode-config ]; then
  mkdir -p "$HOME/.config/opencode"
  cp -R /opt/opencode-config/. "$HOME/.config/opencode/" 2>/dev/null || true
fi
