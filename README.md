# llm-toolkit

Build (and optionally publish) the Docker images that run OpenCode inside a
container — nothing installed on the host.

This repo builds images only. The `llm` CLI, `or-key`, the installer and the
per-repo `.llm-toolkit/` tooling that used to live here have been removed; run
the images directly with `docker run`.

## Images

| Image | Contents |
|---|---|
| `llm-toolkit:base` | Debian bookworm-slim + git, ripgrep, jq, curl, ssh, archive tools, and OSC 52 clipboard shims. No Node, no harness. |
| `llm-toolkit:node` | base + Node 24. |
| `llm-toolkit:opencode` | node + OpenCode (v2 native binary, checksum-verified). |

All images share the entrypoint in `images/base/entrypoint.sh`, which prepares
`/workspace` and runs any hooks under `/etc/llm-toolkit/entrypoint.d/` before
exec'ing the command.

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

## Run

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
  -v opencode-data:/root/.local/share/opencode \
  -e OPENROUTER_API_KEY \
  ghcr.io/jameshudson/llm-toolkit:opencode
```

`/opt/opencode-config` is copied into the writable `/root/.config/opencode` by
the image's entrypoint hook. Run a one-off command with:

```sh
docker run --rm --entrypoint opencode llm-toolkit:opencode --version
```

## Publish

The `images` GitHub Actions workflow (`.github/workflows/images.yml`) builds
amd64 + arm64 and publishes to GHCR as
`ghcr.io/<owner>/llm-toolkit:{base,node,opencode}`. It runs when `images/**`
changes, or on manual dispatch, and cuts a release.

Each layer is tagged three ways:

| Tag | Example | Meaning |
|---|---|---|
| `:<layer>` | `:opencode` | floating latest |
| `:<layer>-<version>` | `:opencode-0.1.0` | release version (`images/VERSION`) |
| `:<layer>-sha-<short>` | `:opencode-sha-abc1234` | immutable, per commit |

Releases are automatic: a push to `main` that changes `images/**` patch-bumps
`images/VERSION`, commits it, publishes the images, and tags `v<version>`. To cut
an explicit version, edit `images/VERSION` in the same push — the auto-bump is
then skipped. To pin an image, use the version or `-sha-` tag.

To publish by hand instead:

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

- There is no display server: the base image ships `xclip`/`xsel`/`wl-copy`
  shims (`images/base/clip/llm-clip`) that forward copies to the host clipboard
  over OSC 52. The terminal must support it (iTerm2, Ghostty, kitty, WezTerm,
  …).
- Harness-specific setup ships in the harness image as a hook under
  `/etc/llm-toolkit/entrypoint.d/` (OpenCode seeds its config that way).
- To add tools, derive an image with `FROM .../llm-toolkit:opencode` (or
  `:base` for no Node) and copy a hook into `/etc/llm-toolkit/entrypoint.d/`.
