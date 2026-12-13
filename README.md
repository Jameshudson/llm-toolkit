# llm-toolkit

A baseline stack of development container images. `:base` carries shared
tooling; one layer per language adds a toolchain; `:opencode` adds an agent.
Projects `FROM` the layer they need, add their own bits, and inherit a
non-root user, a working entrypoint and standard hooks.

## Layers

| Image | Contents |
|---|---|
| `llm-toolkit:base` | Debian bookworm-slim + build-essential, git, ripgrep, fd, jq, curl, ssh, archive tools, sudo, and OSC 52 clipboard shims. No language runtime. |
| `llm-toolkit:node` | `base` + Node 24 (npm's global prefix is user-writable). |
| `llm-toolkit:python` | `base` + Python 3 + venv/pip + uv. |
| `llm-toolkit:go` | `base` + Go (from `golang:1.24-bookworm`). |
| `llm-toolkit:rust` | `base` + Rust via rustup, minimal profile. |
| `llm-toolkit:opencode` | `base` + OpenCode v2 native binary. No Node needed. |

Language layers are independent — all build `FROM :base`, so Docker shares the
base layers. Nothing is a single fat image.

## Using as a base

```dockerfile
# examples/derived/Dockerfile
ARG LLM_IMAGE=ghcr.io/jameshudson/llm-toolkit:opencode
FROM ${LLM_IMAGE}

USER root
RUN apt-get update \
 && apt-get install -y --no-install-recommends postgresql-client \
 && rm -rf /var/lib/apt/lists/*

# The opencode image copies /opt/opencode-config into ~/.config/opencode on start.
COPY config/opencode.jsonc /opt/opencode-config/opencode.jsonc

# Hooks run in name order before the container's command.
COPY hooks/20-project.sh /etc/llm-toolkit/entrypoint.d/20-project.sh
RUN chmod +x /etc/llm-toolkit/entrypoint.d/20-project.sh

USER dev
```

Build and run it (the context is the example directory, not the repo root):

```sh
docker build -f examples/derived/Dockerfile -t my-agent examples/derived
docker run --rm -it -v "$PWD:/workspace" -e OPENROUTER_API_KEY my-agent
```

A complete, buildable example lives in [`examples/derived/`](examples/derived).
Pin a released tag in real projects, e.g. `:python-0.2.0` or the `-sha-` tag.

## Contract

Anything a consumer can rely on; changing it is a breaking change.

| Item | Contract |
|---|---|
| User | `dev` (UID/GID 1000 by default; build args `USER_UID`/`USER_GID`) with passwordless `sudo` |
| Home | `/home/dev` (`$HOME`); config, caches and toolchains live there |
| Working directory | `/workspace` |
| Entrypoint | `/usr/local/bin/entrypoint.sh`; `exec`s the container command |
| Start hooks | `/etc/llm-toolkit/entrypoint.d/*.sh` (sorted), then `/opt/llm-toolkit/on-start.sh`; best-effort, run as `dev` from `/workspace` |
| SSH | Mount the host's `~/.ssh` at `/home/dev/.ssh-host`; the entrypoint copies it to `~/.ssh` and strips host-only `IdentityAgent` lines |
| Clipboard | `xclip`, `xsel`, `wl-copy`, `wl-paste` are shims that forward copies to the host over OSC 52 |
| Build args | `BASE_REF` (language/agent layers), `USER_UID`, `USER_GID`, `TARGETARCH` (multi-arch) |

Hooks that need root should use `sudo` (e.g. `sudo apt-get install …`).

### Bind mounts and UIDs

Images default to UID/GID 1000. On Linux hosts whose user differs, either
rebuild with matching IDs:

```sh
docker build -f images/base/Dockerfile \
  --build-arg USER_UID="$(id -u)" --build-arg USER_GID="$(id -g)" \
  -t llm-toolkit:base .
make build-python   # rebuilds base first, layers inherit it
```

or run the published image with `--user "$(id -u):$(id -g)"` and mount a
writable home. macOS (OrbStack/Docker Desktop) usually needs neither.

## Tags and versions

| Tag | Example | Meaning |
|---|---|---|
| `:<layer>` | `:python` | floating latest |
| `:<layer>-<version>` | `:python-0.2.0` | toolkit release (`images/VERSION`) |
| `:<layer>-sha-<short>` | `:python-sha-abc1234` | immutable, per commit |

`images/VERSION` is the toolkit's release counter, independent of each
language's version. Releases are automatic: a push to `main` that changes
`images/**` patch-bumps the version, publishes every layer, and tags
`v<version>`. While the version is `0.x`, treat every release as potentially
breaking the contract; pin `:<layer>-<version>` or the `-sha-` tag for
reproducible builds.

## Build

```sh
make build            # base + node + python + go + rust + opencode
```

or one layer at a time with `make build-base`, `build-node`, `build-python`,
`build-go`, `build-rust`, `build-opencode`. Local tags are
`llm-toolkit:{base,node,python,go,rust,opencode}`; set
`LLM_REGISTRY=ghcr.io/<you>/` to tag with that prefix instead.

## Run a layer directly

```sh
docker run --rm -it \
  -v "$PWD:/workspace" \
  -e OPENROUTER_API_KEY \
  ghcr.io/jameshudson/llm-toolkit:opencode
```

Provider keys are plain environment variables (`OPENROUTER_API_KEY`,
`DEEPSEEK_API_KEY`, …). To keep config and sessions between runs:

```sh
docker run --rm -it \
  -v "$PWD:/workspace" \
  -v "$HOME/.config/opencode:/opt/opencode-config:ro" \
  -v opencode-data:/home/dev/.local/share/opencode \
  -e OPENROUTER_API_KEY \
  ghcr.io/jameshudson/llm-toolkit:opencode
```

Note the home path is `/home/dev` now, not `/root`.

## Publish

The `images` GitHub Actions workflow (`.github/workflows/images.yml`) builds
amd64 + arm64 and publishes every layer to GHCR as
`ghcr.io/<owner>/llm-toolkit:{base,node,python,go,rust,opencode}`. It runs when
`images/**` changes, or on manual dispatch, and cuts a release.

To publish by hand:

```sh
export LLM_REGISTRY=ghcr.io/jameshudson/
make publish
```

GHCR packages are private by default — run `docker login ghcr.io` (or make the
package public in its settings) before pulling or pushing.

## Dependency updates

Renovate runs self-hosted from `.github/workflows/renovate.yml` (daily, or via
manual dispatch) using the root `renovate.json`. It updates:

- the base images (`debian`, `node`, `golang` Docker tags);
- the GitHub Actions used in `.github/workflows/`;
- pinned tool versions declared with `# renovate:` — OpenCode
  (`anomalyco/opencode` releases), uv (PyPI) and Rust (`rust-lang/rust` tags).

OpenCode patch/minor bumps auto-merge; a merge changes `images/**`, so
`images.yml` rebuilds and publishes. Add a `RENOVATE_TOKEN` repo secret: a
classic PAT with `repo` + `workflow`. The token must also perform the
auto-merge — merges made with the workflow's own `GITHUB_TOKEN` do not trigger
`images.yml`.

## Notes

- There is no display server: the clipboard shims rely on the terminal
  supporting OSC 52 (iTerm2, Ghostty, kitty, WezTerm, …).
- Python installs should go in a virtualenv (`python3 -m venv .venv`); Debian
  marks the system interpreter as externally managed.
- Go uses `GOPATH=/home/dev/go` and `GOTOOLCHAIN=local`; install a different
  toolchain explicitly if a project requires it.
- Builds are multi-arch (`linux/amd64`, `linux/arm64`); the OpenCode binary is
  selected by `TARGETARCH` and verified against the release `SHA256SUMS`.
