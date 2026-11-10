# OpenCode Dev Box

**English** | [Italiano](README.it.md)

A simple way to run [OpenCode](https://opencode.ai) in a Docker container while
working directly on the project files stored on the host.

The image is built on Debian slim by default and contains OpenCode plus a few
basic tools (`ca-certificates`, `curl`, `git`, `openssh-client`, `sudo`, `tar`).
You can choose a different Linux base image for each project; the build installs
the same tools when the base provides `apt`, `apk`, `dnf` or `yum`. Everything
else is installed inside the container when needed, without touching the host
installation.

Repository: <https://github.com/simonerancati/opencode-containerized>

## Features

- **OpenCode ready to use**: the standalone binary is downloaded during the
  build, so nothing has to be installed on the host.
- **Isolated per-project state**: configuration, login, sessions, cache and
  tools installed at runtime stay in `.opencode-box/` inside the project.
- **Custom base image per project**: choose the image with
  `oc build --base IMAGE`; the choice is saved in `.opencode-box/box.conf` and
  kept by later updates.
- **Files owned by you**: the user inside the container uses the same UID/GID
  as the host user.
- **Optional resource limits**: CPUs, memory, ports and extra mounts can be
  configured from the command line.
- **Explicit updates**: `oc update` rebuilds the image with the latest
  OpenCode version, the saved base image and its system updates. Nothing is
  updated automatically.
- **Two ways to use it**: the `oc` script or `docker compose`.
- **Corporate networks**: standard proxy variables and private CA certificates
  are forwarded to the container.

## Prerequisites

- Docker (Docker Desktop on macOS/Windows, Docker Engine on Linux) with the
  daemon running.
- `git`, to clone the repository.
- `amd64` or `arm64` architecture.
- A terminal with 256-color support.

## Installation

```bash
git clone https://github.com/simonerancati/opencode-containerized.git opencode-devbox
cd opencode-devbox
export PATH="$PWD/bin:$PATH"   # add to ~/.bashrc or ~/.zshrc to make it permanent
```

## Quick start

From the project folder you want to work on:

```bash
cd /path/to/your/project

oc init   # creates .env, .opencode-box and box.conf, builds the image
oc        # starts OpenCode in the current folder
```

On first launch, use `/connect` inside OpenCode to log in to a provider. The
credentials are stored in `.opencode-box/data` inside the project folder, so
they remain available to later containers started from there.

`oc init` also creates the `.env` file in the root of this repository if it
does not exist yet. That file contains the settings used by `oc` and
`docker compose` (see [API keys and variables](#api-keys-and-variables)).
The base image and the image tag are saved per project in
`.opencode-box/box.conf` (Debian by default).

## Commands

```bash
oc                            # OpenCode TUI (mounts $PWD in /workspace)
oc run "explain this repo"    # arguments passed to opencode
oc shell                      # interactive bash inside the container
oc exec -- git status         # run any command
oc exec -- npm test           # ...including project tools
oc paths                      # show the paths and image in use
oc clean                      # remove local state (alias: oc delete)
oc clean --dry-run            # show what would be removed
oc clean --all                # also remove the saved image settings
oc init                       # create .env, local folders, build the image
oc build                      # rebuild after changing the Dockerfile
oc build --base node:22       # rebuild from another base (saved for the project)
oc update                     # alias for build: use the saved base and update
oc help                       # help
```

To work on another folder without changing directory:

```bash
oc --workspace ~/projects/my-project
# or
WORKSPACE=~/projects/my-project oc
```

## Options

Options go **before the command** and override environment variables. Every
option that takes a value also supports the `--name=value` form. `build`,
`update` and `init` also accept `--base` and `--image` after the command.

| Option | Default | Meaning |
| --- | --- | --- |
| `-c, --cpus N` | none | CPU limit (e.g. `2`, `1.5`, `0.5`) |
| `-m, --memory SIZE` | none | memory limit (e.g. `4g`, `512m`) |
| `--base IMAGE` | `debian:stable-slim` | base image, saved per project |
| `--image NAME` | `opencode-devbox:latest` | image name/tag, saved per project |
| `--workspace DIR` | `$PWD` | host folder mounted in `/workspace` |
| `--box-dir DIR` | `$WORKSPACE/.opencode-box` | local folder for config/cache/tools |
| `-p, --port SPEC` | – | publish a port (e.g. `4096:4096`), repeatable |
| `--network NAME` | Docker default bridge | Docker network to join (e.g. `bridge`, `mynet`, `host`, `none`) |
| `-v, --mount SPEC` | – | extra bind mount (e.g. `~/data:/data:ro`), repeatable |
| `--docker-arg ARG` | – | extra argument for `docker run`, repeatable |
| `--env-file FILE` | – | extra environment file, repeatable |
| `--docker-socket` | off | mount `/var/run/docker.sock` |
| `--no-docker-socket` | – | do not mount it (default) |
| `--ephemeral` | off | use temporary state, removed when the command exits |
| `-h, --help` | – | show help |
| `--` | – | everything after it is passed to opencode |

Examples:

```bash
oc -c 2 -m 4g                     # TUI with 2 CPUs and 4 GB of RAM
oc --cpus 0.5 --memory 1g shell   # limits for the shell too
oc --port 4096:4096               # publish the Web UI port
oc --network mynet                # join a user-defined bridge network
oc --mount ~/dataset:/dataset:ro  # extra read-only data
oc --workspace ~/other-project    # work on another folder
oc --box-dir ~/.cache/oc-box      # keep state outside the project
oc build --base node:22           # use another base for this project
oc --base python:3.12             # change base, rebuild and start
oc -- --server http://localhost:4096   # flags passed directly to opencode
```

The parser stops at the first argument that is not an `oc` option: from
there on everything is passed to `opencode`. So `oc --server ...` works too;
use `--` when you want to be explicit.

## Where files live

The container always uses `/workspace` as its working directory. OpenCode
configuration, login, sessions and cache stay in a project-local folder, not in
the host's `~/.config/opencode` or `~/.local/share/opencode`. `$BOX_DIR` is the
local folder selected with `--box-dir`/`OC_BOX_DIR` (default:
`$WORKSPACE/.opencode-box`):

| Host | Container | Notes |
| --- | --- | --- |
| `$WORKSPACE` (default: `$PWD`) | `/workspace` | code + container workdir |
| `$BOX_DIR/config` | `/home/dev/.config/opencode` | configuration, agents, skills |
| `$BOX_DIR/local` | `/home/dev/.local` | tools installed at runtime (npm, pipx, uv) |
| `$BOX_DIR/data` | `/home/dev/.local/share/opencode` | login, sessions, database |
| `$BOX_DIR/state` | `/home/dev/.local/state/opencode` | service state and logs |
| `$BOX_DIR/cache` | `/home/dev/.cache/opencode` | cache |
| `$BOX_DIR/box.conf` | – | base image and image tag (not mounted) |
| `~/.gitconfig`, `~/.ssh` | same, **read-only** | if present (`oc` only) |
| `$SSH_AUTH_SOCK` | `/tmp/ssh-agent.sock` | SSH agent forwarding (`oc` only) |

Each project therefore has its own isolated OpenCode installation: the host
setup is never touched. `.opencode-box/` is created on first launch with a
`.gitignore` (`*`) inside, so it does not pollute the repository.

`box.conf` records the image settings for the project:

```ini
IMAGE=opencode-devbox:myproject-1234567890
BASE_IMAGE=node:22
```

`oc build --base IMAGE` (or `oc --base IMAGE`) updates it and rebuilds the
image. `oc update` keeps the saved base. The image tag is also project-specific
when the base is not Debian, so different projects do not overwrite each other.

If you prefer to keep the state elsewhere (for example because the database can
grow to hundreds of MB):

```bash
oc --box-dir ~/.local/state/opencode-box
# or
OC_BOX_DIR=~/.local/state/opencode-box oc
```

To share the login between multiple projects, copy `.opencode-box/data` from one
project to another.

To remove the project-local state:

```bash
oc clean              # asks for confirmation
oc clean --dry-run    # show what would be removed
oc clean --yes        # do not ask for confirmation
oc clean --env        # also remove the repository .env file
oc clean --all        # also remove the saved image settings
```

`oc delete` is an alias for `oc clean`. By default it removes the state
subfolders but keeps `box.conf`, so the base image is not forgotten. `--all`
removes `box.conf` too, while `--env` also removes the repository `.env` file.
It does not remove the workspace, the repository or the Docker image.

To run a single session without leaving project-local state:

```bash
oc --ephemeral
oc --ephemeral shell
```

`--ephemeral` uses a temporary directory instead of `.opencode-box` and removes
it when the command exits. Login, sessions and tools installed during the
session are not kept. The `.env` file is still read, so API keys remain
available. It reads `box.conf` but does not write it, and it cannot be combined
with `--box-dir`/`OC_BOX_DIR` or with `--base`/`OC_BASE_IMAGE`.

## Custom base image

By default the image is built from `debian:stable-slim`. To use a different
base for a project:

```bash
oc build --base node:22
# or, to rebuild and start immediately
oc --base python:3.12
```

The choice is saved in `.opencode-box/box.conf` and is used by later builds:
`oc update` updates OpenCode and the base packages without changing the base
image. To change it again, run `oc build --base IMAGE`.

This is useful when the project needs tools that are already included in an
image (for example `node:22`, `python:3.12`, `golang:1.22` or an internal
image). The OpenCode state in `.opencode-box` (login, sessions, data) is kept;
only the image is rebuilt. Tools installed in `.opencode-box/local` stay
available, while packages previously installed with `apt` inside the container
are not part of the new image.

The image tag is project-specific when the base is not Debian
(`opencode-devbox:<project>-<hash>`), so projects with different bases do not
overwrite each other. `--image NAME` selects an explicit tag and is saved too;
`OC_IMAGE` is a one-off override.

Any Linux image with a POSIX shell and a libc compatible with the OpenCode
binary can be used. The build installs `git`, `curl`, `tar`, `bash` and `sudo`
when it finds `apt`, `apk`, `dnf` or `yum`; with other images it assumes the
base already provides them. Images without a shell (for example `distroless`
or `scratch`) are not supported. Alpine-based images are accepted only if the
OpenCode binary runs on their libc.

`oc` uses `--pull` on every build, so a mutable tag such as `node:22` can move.
For a fixed base, use a version tag or a digest:

```bash
oc build --base node:22@sha256:...
```

`oc paths` shows the saved image, the base and the `box.conf` path. To reset
the state but keep the base, use `oc clean`; `oc clean --all` removes the image
settings too.

## API keys and variables

Provider API keys go in the `.env` file in the root of this repository. If the
file does not exist yet, you can start from the template:

```bash
cp .env.example .env
```

If `oc init` already created it, add the keys to that file. For example:

```bash
ANTHROPIC_API_KEY=sk-ant-...
OPENAI_API_KEY=sk-...
OPENROUTER_API_KEY=sk-or-...
```

`oc` automatically passes that file to the container, so the keys are
available both in the TUI and in `oc shell`. `docker compose` reads it too.

Environment variables supported by `oc` (equivalent to the options):

| Variable | Option | Default | Meaning |
| --- | --- | --- | --- |
| `OC_BASE_IMAGE` | `--base` | `debian:stable-slim` | one-off base image override (not saved) |
| `OC_IMAGE` | `--image` | `opencode-devbox:latest` | one-off image name/tag override (not saved) |
| `OC_CPUS` | `-c, --cpus` | none | CPU limit |
| `OC_MEMORY` | `-m, --memory` | none | memory limit |
| `OC_DOCKER_ARGS` | `--docker-arg` | – | extra arguments for `docker run` |
| `OC_DOCKER_SOCKET` | `--docker-socket` | `0` | mount `/var/run/docker.sock` |
| `OC_NETWORK` | `--network` | Docker default bridge | Docker network to join |
| `WORKSPACE` | `--workspace` | `$PWD` | host folder mounted in `/workspace` |
| `OC_BOX_DIR` | `--box-dir` | `$WORKSPACE/.opencode-box` | local folder for config/cache/tools |

The `--base` and `--image` options save the choice in `.opencode-box/box.conf`;
the corresponding environment variables are one-off overrides.

`oc` also forwards `HTTP_PROXY`, `HTTPS_PROXY`, `ALL_PROXY`, `NO_PROXY` (and
their lowercase variants) and `NODE_EXTRA_CA_CERTS`; see
[Proxy and certificates](#proxy-and-certificates).

## Resource limits (CPU and memory)

By default the container can use all host resources. To limit it, use `--cpus`
and `--memory` (or the `OC_CPUS` / `OC_MEMORY` variables):

```bash
oc --cpus 2 --memory 4g               # TUI with 2 CPUs and 4 GB of RAM
oc -c 1 -m 1g exec -- npm test        # applies to any subcommand
OC_CPUS=2 OC_MEMORY=4g oc             # same effect via the environment
```

The values are the ones accepted by `docker run --cpus` / `--memory`: CPUs as a
number of cores (fractional values allowed), memory with a `b`, `k`, `m` or `g`
suffix. If either one is not set, that limit is not applied.

With `docker compose`, put the limits in `.env`:

```bash
OC_CPUS=2
OC_MEMORY=4g
```

and they apply to `docker compose run --rm devbox`.

## Networking

By default the container uses Docker's default bridge network. To join a
user-defined bridge network:

```bash
docker network create mynet
oc --network mynet
```

The same through the environment:

```bash
OC_NETWORK=mynet oc
```

`--network` accepts the same values as `docker run --network`: `bridge`,
`host`, `none`, a network name, or `container:<name|id>`. A user-defined
network must already exist; `oc` does not create it. User-defined bridge
networks provide automatic DNS between containers, while Docker's default
bridge does not.

With `--network host`, published ports such as `-p 4096:4096` are ignored.
With `--network none`, the container has no network access.

### Proxy and certificates

`oc` forwards the standard proxy variables from the host environment:
`HTTP_PROXY`, `HTTPS_PROXY`, `ALL_PROXY`, their lowercase variants and
`NO_PROXY`. When a proxy is configured, it always adds `localhost`,
`127.0.0.1` and `::1` to `NO_PROXY`, because OpenCode uses loopback connections
between the CLI and its background service.

If `NODE_EXTRA_CA_CERTS` points to a PEM file on the host, `oc` mounts it
read-only in the container and sets the variable to the container path. This
lets OpenCode trust a corporate proxy or inspection certificate.

The same variables can be set in `.env` to keep them for every run. In that
case, include the loopback addresses in `NO_PROXY` yourself:

```bash
HTTP_PROXY=http://proxy.example.com:8080
HTTPS_PROXY=http://proxy.example.com:8080
NO_PROXY=localhost,127.0.0.1,::1
```

With `.env`, `NODE_EXTRA_CA_CERTS` must be a path inside the container; mount
the PEM file with `--mount`/`-v` (or add the volume in `compose.yaml`). Host
environment variables take precedence over the same variable in `.env`.

For builds behind a proxy, `oc` passes the proxy variables as Docker build
arguments. `docker compose` uses the proxy configuration of the Docker client
or explicit `build.args`, and passes variables from `.env` to the container.

For other `docker run` options, `--docker-arg` remains available.

## Installing tools in the container

OpenCode can install what it needs directly inside the container: just ask in
the prompt (for example "install ripgrep and jq and use jq to filter this JSON"),
or do it manually from `oc shell`:

```bash
# inside the container
sudo apt-get update && sudo apt-get install -y ripgrep jq make python3 python3-venv
sudo apt-get install -y nodejs npm   # to use npm tools
npm install -g typescript eslint
sudo apt-get install -y pipx
pipx install ruff
```

What survives when the container stops:

| Installation | Persists? |
| --- | --- |
| `npm install -g ...` (prefix `~/.local`) | ✅ in `.opencode-box/local` |
| `pipx install ...`, `uv tool install ...` | ✅ in `.opencode-box/local` |
| `sudo apt-get install ...` | ❌ current session only |

Packages installed in `~/.local` remain, but the runtime that executes them (for
example `node` or `python`) must be reinstalled if it came from `apt`. To keep a
system package permanently, add it to the `Dockerfile` (*base essentials*
section) and rebuild with `oc build`, or choose a base image that already
contains the tools you need:

```bash
oc build --base node:22
```

## docker compose alternative

```bash
cp .env.example .env       # set the correct WORKSPACE, USER_ID and GROUP_ID
oc init                    # create the local folders (.opencode-box)
docker compose build
docker compose run --rm devbox            # start opencode
docker compose run --rm devbox bash       # shell
docker compose run --rm devbox git status # command
```

Compose uses `WORKSPACE` from `.env` as the folder mounted in `/workspace` and
as the base for `.opencode-box/`; `OC_CPUS` and `OC_MEMORY` in `.env` apply the
resource limits. `OC_BASE_IMAGE` in `.env` selects the base image for
`docker compose build`, and `OC_IMAGE` selects the image tag. Unlike `oc`,
compose does not read `.opencode-box/box.conf`, so use separate `.env` files if
you need different bases for different projects. Set `WORKSPACE` to the path of
the project you want to work on (`.` if the project is this repository). Unlike
`oc`, the compose setup does not mount `~/.gitconfig`, `~/.ssh` or the SSH
agent: if you need them, add the volumes to `compose.yaml`.

## Docker inside the container (optional)

To use `docker`/`docker compose` from inside the container, you need the host
socket:

```bash
oc --docker-socket shell     # equivalent to OC_DOCKER_SOCKET=1 oc shell
```

The socket gives the container root privileges on the host: use it only if you
really need it. The `docker` CLI is not included in the image; install it for the
session with `sudo apt-get install -y docker.io` (or add it to the `Dockerfile`
if you always need it) and rebuild with `oc build`.

## Customizing and updating the image

The base image and image tag are project settings, not fixed in the Dockerfile.
Use `--base` to change them:

```bash
oc build --base node:22
oc update
```

`oc update` rebuilds the image with the latest OpenCode version and the system
updates available in the saved base; it does not change the base. With `oc`,
every build uses `--pull` and a `CACHE_BUST` that invalidates the OpenCode
layer.

To add packages to the image itself, edit the `Dockerfile` (*base essentials*
section) and rebuild:

```bash
oc build --no-cache
```

The default base is `debian:stable-slim`, which follows the current Debian
stable release. For a reproducible base, use an explicit tag or digest:

```bash
oc build --base debian:trixie-slim
oc build --base debian:trixie-slim@sha256:...
```

The image is never updated automatically: `oc` only builds it when it does not
exist yet. On an interactive terminal it asks for confirmation first; in
scripts and other non-interactive contexts it builds without prompting. To
apply OpenCode and base updates, run:

```bash
oc update
oc build --no-cache
```

OpenCode may notify you when a new version is available. Updates made from
inside the container are temporary, because the container filesystem is
discarded when it exits: always use `oc update` to keep the new version in
the image.

With `docker compose`, set `OC_BASE_IMAGE` and `OC_IMAGE` in `.env` and trigger
updates manually:

```bash
docker compose build --pull --no-cache
```

The `oc help` command lists all available options (`--base`, `--image`,
`--cpus`, `--memory`, `--port`, `--network`, `--mount`, `--workspace`,
`--box-dir`, `--docker-arg`, `--env-file`, `--docker-socket`, `--ephemeral`,
…), the `clean`/`delete` commands, and their
`--yes`/`--dry-run`/`--env`/`--all` options.

## Repository structure

```text
.
├── bin/              # contains the oc wrapper: build, launch, shell, exec, paths
├── Dockerfile        # OpenCode on a configurable Linux base
├── compose.yaml      # Docker Compose alternative
├── .env.example      # template for UID/GID, workspace, base and API keys
├── README.md         # English documentation (default)
└── README.it.md      # Italian documentation
```

## Notes and troubleshooting

- **Docker is not responding** → start Docker Desktop (or the daemon): `oc` checks it and reports the problem.
- **Files have the wrong owner (Linux)** → rebuild with the correct UIDs. With `oc`, `oc build` automatically uses the host's `id -u`/`id -g`; with compose, set `USER_ID` and `GROUP_ID` in `.env`.
- **A tool "disappears" after a restart** → it was an apt package: add it to the `Dockerfile`, choose a base that provides it (`oc build --base IMAGE`), or reinstall it for the session. Packages in `~/.local` (npm/pipx) persist.
- **You need tools already included in another image** → run `oc build --base IMAGE`; the choice is saved per project and `oc update` keeps it. The project state in `.opencode-box` is not removed.
- **The saved base is not being used** → check `oc paths`; if the image was built from another base, run `oc build --base IMAGE`.
- **The container uses too much RAM/CPU** → use `oc --cpus 2 --memory 4g` (or `OC_CPUS`/`OC_MEMORY`, see [Resource limits](#resource-limits-cpu-and-memory)).
- **Strange characters/colors in the TUI** → set `TERM=xterm-256color` (already done) and use a terminal with 256-color support.
- **Web UI / server unreachable** → networking is isolated in the container; publish the port, e.g. `oc --port 4096:4096`.
- **Local state too large / needs sharing** → use `--box-dir /shared/path` (or `OC_BOX_DIR=...`); the database in `.opencode-box/data` can grow to hundreds of MB.
- **The image does not update by itself** → this is expected: run `oc update` to rebuild it with the latest OpenCode version and the saved base's system updates.
- **You want to start from scratch** → run `oc clean` (or `oc delete`) to remove the project's local state while keeping the base image. Add `--all` to remove the image settings too. You lose login, sessions and tools installed for that project.
- **You want a throwaway session** → use `oc --ephemeral`; its state is deleted when the command exits.
