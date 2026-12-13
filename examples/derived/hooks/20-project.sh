#!/usr/bin/env bash
# Example project hook — runs on every container start, in /workspace, as the
# `dev` user, before the command. Keep it idempotent.
set -euo pipefail

# Fail fast if the extra tool this image installed is missing.
command -v psql >/dev/null || { echo "project hook: psql not found" >&2; exit 1; }
