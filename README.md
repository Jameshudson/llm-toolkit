# llm-toolkit

A baseline container stack for coding agents. Publish `base`, `node` and
`opencode` images once; other projects `FROM` them, add their tools and config,
and inherit a working entrypoint, SSH handling and clipboard support.

This repo builds the images only — there is no CLI. Consume them with
`docker run` or, more commonly, as the base of another Dockerfile.

## Layers

| Image | Contents |
|---|---|
| `llm-toolkit:base` | Debian bookworm-slim + git, ripgrep, jq, curl, ssh, archive tools, and OSC 52 clipboard shims. No Node, no harness. |
| `llm-toolkit:node` | `base` + Node 24 (copied from `node:24-bookworm-slim`). |
| `llm-toolkit:opencode` | `node` + OpenCode v2 (native binary, checksum-verified), with its config-seeding hook. |

## Using as a base

```dockerfile
# examples/derived/Dockerfile
ARG LLM_IMAGE=ghcr.io/jameshudson/llm-toolkit:opencode
FROM ${LLM_IMAGE}

RUN apt-get update \
 && apt-get install -y --no-install-recommends postgresql-client \
 && rm -rf /var/lib/apt/lists/*

# The opencode image copies /opt/opencode-config into ~/.config/opencode on start.
COPY config/opencode.jsonc /opt/opencode-config/opencode.jsonc

# Hooks run in name order before the container's command.
COPY hooks/20-project.sh /etc/llm-toolkit/entrypoint.d/20-project.sh
RUN chmod +x /etc/llm-toolkit/entrypoint.d/20-project.sh
```

Build and run it (the context is the example directory, not the repo root):

```sh
docker build -f examples/derived/Dockerfile -t my-agent examples/derived
docker run --rm -it -v "$PWD:/workspace" -e OPENROUTER_API_KEY my-agent
```

A complete, buildable example lives in [`examples/derived/`](examples/derived).
Pin a released tag in real projects, e.g.
`:opencode-0.1.2` or `:opencode-sha-abc1234`.

## Contract

Anything a consumer can rely on; changing it is a breaking change.

| Item | Contract |
|---|---|
| User | `root` |
| Working directory | `/workspace` |
| Entrypoint | `/usr/local/bin/entrypoint.sh`; `exec`s the container command |
| Start hooks | `/etc/llm-toolkit/entrypoint.d/*.sh` (sorted), then `/opt/llm-toolkit/on-start.sh`; best-effort, run from `/workspace` |
| SSH | Mount the host's `~/.ssh` at `/root/.ssh-host`; the entrypoint copies it to `/root/.ssh` and strips host-only `IdentityAgent` lines |
| Clipboard | `xclip`, `xsel`, `wl-copy`, `wl-paste` are shims that forward copies to the host over OSC 52 |
| Build args | `BASE_REF` (node), `NODE_REF` (harness), `OPENCODE_VERSION`, `TARGETARCH` (multi-arch builds) |

The base entrypoint knows nothing about any harness; harness-specific setup
ships as a hook inside the harness image (OpenCode seeds its config that way).

## Tags and versions

| Tag | Example | Meaning |
|---|---|---|
| `:<layer>` | `:opencode` | floating latest |
| `:<layer>-<version>` | `:opencode-0.1.2` | toolkit release (`images/VERSION`) |
| `:<layer>-sha-<short>` | `:opencode-sha-abc1234` | immutable, per commit |

`images/VERSION` is the toolkit's own release counter, independent of the
OpenCode version inside the image. Releases are automatic: a push to `main`
that changes `images/**` patch-bumps the version, publishes, and tags
`v<version>`. While the version is `0.x`, treat every release as potentially
breaking the contract; pin `:<layer>-<version>` or the `-sha-` tag for
reproducible builds.

## Build

```sh
make build            # base -> node -> opencode
```

or one layer at a time with `make build-base`, `make build-node`,
`make build-opencode`. Local tags are `llm-toolkit:{base,node,opencode}`; set
`LLM_REGISTRY=ghcr.io/<you>/` to tag with that prefix instead.

Without make:

```sh
docker build -f images/base/Dockerfile -t llm-toolkit:base .
docker build -f images/node/Dockerfile \
  --build-arg BASE_REF=llm-toolkit:base -t llm-toolkit:node .
docker build -f images/opencode/Dockerfile \
  --build-arg NODE_REF=llm-toolkit:node -t llm-toolkit:opencode .
```

## Run the top layer directly

```sh
docker run --rm -it \
  -v "$PWD:/workspace" \
  -e OPENROUTER_API_KEY \
  ghcr.io/jameshudson/llm-toolkit:opencode
```

Provider keys are plain environment variables (`OPENROUTER_API_KEY`,
`DEEPSEEK_API_KEY`, …). To keep config and sessions between runs, mount
`/root/.config/opencode` and/or `/root/.local/share/opencode`:

```sh
docker run --rm -it \
  -v "$PWD:/workspace" \
  -v "$HOME/.config/opencode:/opt/opencode-config:ro" \
  -v opencode-data:/root/.local/share/opencode \
  -e OPENROUTER_API_KEY \
  ghcr.io/jameshudson/llm-toolkit:opencode
```

Run a one-off command with:

```sh
docker run --rm --entrypoint opencode llm-toolkit:opencode --version
```

## Publish

The `images` GitHub Actions workflow (`.github/workflows/images.yml`) builds
amd64 + arm64 and publishes to GHCR as
`ghcr.io/<owner>/llm-toolkit:{base,node,opencode}`. It runs when `images/**`
changes, or on manual dispatch, and cuts a release.

To publish by hand:

```sh
export LLM_REGISTRY=ghcr.io/jameshudson/
make publish
```

GHCR packages are private by default — run `docker login ghcr.io` (or make the
package public in its settings) before pulling or pushing.

## Dependency updates

Renovate runs self-hosted from `.github/workflows/renovate.yml` (daily, or via
manual dispatch) using the root `renovate.json`. It opens PRs for:

- the Dockerfile base images (`debian:bookworm-slim`, `node:24-bookworm-slim`);
- the GitHub Actions used in `.github/workflows/`;
- the OpenCode release — `images/opencode/Dockerfile` tracks plain `vX.Y.Z` tags
  from `anomalyco/opencode` GitHub releases (`extractVersion` skips the repo's
  `vscode-v*`, `process-daemon-v*` and `cli-rs-v*` lines), since the npm package
  stays on 1.x.

OpenCode patch/minor bumps auto-merge; the merge lands on `main`, changes
`images/**`, and `images.yml` rebuilds and publishes. Add a `RENOVATE_TOKEN`
repo secret: a classic PAT with `repo` + `workflow`. The token also has to
perform the auto-merge — merges made with the workflow's own `GITHUB_TOKEN` do
not trigger `images.yml`.

## Notes

- There is no display server: the clipboard shims rely on the terminal
  supporting OSC 52 (iTerm2, Ghostty, kitty, WezTerm, …).
- The images run as root. A consumer that needs another user must handle it in
  its own Dockerfile and hook.
- Builds are multi-arch (`linux/amd64`, `linux/arm64`); the OpenCode binary is
  selected by `TARGETARCH` and verified against the release `SHA256SUMS`.
