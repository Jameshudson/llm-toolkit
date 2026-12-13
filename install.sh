#!/usr/bin/env bash
# install.sh — install the llm CLI on this machine.
#
# From a clone:
#   ./install.sh [--prefix DIR]
#
# Via curl (no clone needed — downloads the toolkit):
#   curl -fsSL https://raw.githubusercontent.com/Jameshudson/llm-toolkit/main/install.sh | bash
#   curl -fsSL .../install.sh | bash -s -- --prefix /usr/local
#
# Env / flags:
#   PREFIX     install prefix (default ~/.local)      --prefix DIR
#   LLM_REPO   GitHub owner/repo                      --repo owner/repo
#   LLM_REF    branch or tag (default main)           --ref REF
#   LLM_REGISTRY  image registry prefix               --registry PREFIX
#                 (default ghcr.io/<repo owner>/; empty = build locally)
#
# Copies the toolkit to <prefix>/share/llm-toolkit and puts `llm` and `or-key`
# on PATH via wrappers in <prefix>/bin. Remove with ./uninstall.sh.
set -euo pipefail

REPO="${LLM_REPO:-Jameshudson/llm-toolkit}"
REF="${LLM_REF:-main}"

PREFIX="${PREFIX:-$HOME/.local}"
REGISTRY_SET=""
if [ -n "${LLM_REGISTRY+x}" ]; then
  REGISTRY="$LLM_REGISTRY"; REGISTRY_SET=1
else
  REGISTRY=""
fi
while [ $# -gt 0 ]; do
  case "$1" in
    --prefix)   PREFIX="${2:?--prefix needs a value}"; shift 2 ;;
    --prefix=*) PREFIX="${1#*=}"; shift ;;
    --repo)     REPO="${2:?--repo needs a value}"; shift 2 ;;
    --ref)      REF="${2:?--ref needs a value}"; shift 2 ;;
    --registry)   REGISTRY="${2:?--registry needs a value}"; REGISTRY_SET=1; shift 2 ;;
    --registry=*) REGISTRY="${1#*=}"; REGISTRY_SET=1; shift ;;
    -h|--help)  echo "usage: install.sh [--prefix DIR] [--repo owner/repo] [--ref REF] [--registry PREFIX]"; exit 0 ;;
    *)          PREFIX="$1"; shift ;;
  esac
done
DEST="$PREFIX/share/llm-toolkit"
BIN="$PREFIX/bin"

say() { printf '%s\n' "$*"; }

say "llm-toolkit installer"
say "  to: $DEST"
say

# --- prerequisites ------------------------------------------------------------
if ! command -v docker >/dev/null 2>&1; then
  say "  ! docker not found — install OrbStack (brew install --cask orbstack) or Docker Desktop"
elif ! docker info >/dev/null 2>&1; then
  say "  ! docker daemon not reachable — start your container runtime before running llm"
fi

# --- source the toolkit: a local clone, else download it ----------------------
tmp=""
cleanup() { if [ -n "$tmp" ]; then rm -rf "$tmp"; fi; }
trap cleanup EXIT

SRC=""
self="${BASH_SOURCE[0]:-}"
if [ -n "$self" ] && [ -f "$self" ]; then
  candidate="$(cd "$(dirname "$self")" && pwd)"
  [ -f "$candidate/bin/llm" ] && SRC="$candidate"
fi

if [ -z "$SRC" ]; then
  command -v curl >/dev/null 2>&1 || { say "  ! curl not found — needed to download the toolkit"; exit 1; }
  command -v tar  >/dev/null 2>&1 || { say "  ! tar not found — needed to unpack the toolkit"; exit 1; }
  tmp="$(mktemp -d)"
  say "  downloading ${REPO}@${REF} ..."
  if ! curl -fsSL "https://codeload.github.com/${REPO}/tar.gz/${REF}" | tar -xz -C "$tmp"; then
    say "  ! failed to download ${REPO}@${REF} (set --repo/--ref?)"
    exit 1
  fi
  for d in "$tmp"/*/; do [ -d "$d" ] && { SRC="${d%/}"; break; }; done
  [ -n "$SRC" ] && [ -f "$SRC/bin/llm" ] || { say "  ! download did not contain the toolkit"; exit 1; }
fi

# --- copy the toolkit ---------------------------------------------------------
mkdir -p "$DEST" "$BIN"
for item in bin images template include.mk; do
  rm -rf "$DEST/$item"
  cp -R "$SRC/$item" "$DEST/$item"
done
say "  installed toolkit to $DEST"

# Record where this install's images live. bin/llm defaults to this registry, so
# an installed CLI re-pulls published images on every launch; a git clone has no
# .registry and keeps using local tags.
if [ -n "$REGISTRY_SET" ]; then
  reg="$REGISTRY"
else
  reg="ghcr.io/$(printf '%s' "${REPO%%/*}" | tr '[:upper:]' '[:lower:]')/"
fi
if [ -n "$reg" ]; then
  printf '%s\n' "$reg" > "$DEST/.registry"
  say "  registry: $reg (images re-pull on launch; LLM_PULL=0 to skip)"
else
  rm -f "$DEST/.registry"
  say "  registry: none (local images, built on demand)"
fi

# --- wrappers -----------------------------------------------------------------
for c in llm or-key; do
  printf '#!/usr/bin/env bash\nexec "%s/bin/%s" "$@"\n' "$DEST" "$c" > "$BIN/$c"
  chmod +x "$BIN/$c"
done
say "  installed: $BIN/{llm,or-key}"

# --- PATH ---------------------------------------------------------------------
case ":$PATH:" in
  *":$BIN:"*) say "  PATH: ok ($BIN is already on PATH)";;
  *) say "  PATH: add this to your shell profile (~/.zshrc):"
     say "          export PATH=\"$BIN:\$PATH\"";;
esac

say
say "next:"
say "  cd <your-project> && llm init && llm opencode   # llm prompts for your key once"
