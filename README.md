# OpenCode Dev Box

**English** | [Italiano](README.it.md)

A simple way to run [OpenCode](https://opencode.ai) in a Docker container while
working directly on the project files stored on the host.

The image is based on Debian slim and contains OpenCode plus a few basic tools
(`ca-certificates`, `curl`, `git`, `openssh-client`, `sudo`, `tar`). Everything
else is installed inside the container when needed, without touching the host
installation.

Repository: <https://github.com/simonerancati/opencode-containerized>

## Features

- **OpenCode ready to use**: the standalone binary is downloaded during the
  build, so nothing has to be installed on the host.
- **Isolated per-project state**: configuration, login, sessions, cache and
  tools installed at runtime stay in `.opencode-box/` inside the project.
- **Files owned by you**: the user inside the container uses the same UID/GID
  as the host user.
- **Optional resource limits**: CPUs, memory, ports and extra mounts can be
  configured from the command line.
- **Automatic updates**: `bin/oc` compares the installed OpenCode version with
  the latest published one and rebuilds the image only when a new release is
  out, keeping the previous image if the build fails.
- **Two ways to use it**: the `bin/oc` script or `docker compose`.

## Prerequisites

- Docker (Docker Desktop on macOS/Windows, Docker Engine on Linux) with the
  daemon running.
- `git`, to clone the repository.
- `curl` or `wget`, used by `bin/oc` to check for new OpenCode versions.
- `amd64` or `arm64` architecture.
- A terminal with 256-color support.

## Installation

```bash
git clone https://github.com/simonerancati/opencode-containerized.git opencode-devbox
cd opencode-devbox
chmod +x bin/oc          # if the executable bit was not preserved by the clone
```

## Quick start

From the project folder you want to work on:

```bash
cd /path/to/your/project

/path/to/opencode-devbox/bin/oc init   # creates .env and .opencode-box, builds the image
/path/to/opencode-devbox/bin/oc        # starts OpenCode in the current folder
```

Alternatively, add `bin/oc` to your `PATH` (or create an alias) and use `oc`
from any project:

```bash
oc init
oc
```

On first launch, use `/connect` inside OpenCode to log in to a provider. The
credentials are stored in `.opencode-box/data` inside the project folder, so
they remain available to later containers started from there.

`bin/oc init` also creates the `.env` file in the root of this repository if it
does not exist yet. That file contains the settings used by `bin/oc` and
`docker compose` (see [API keys and variables](#api-keys-and-variables)).

## Commands

```bash
bin/oc                            # OpenCode TUI (mounts $PWD in /workspace)
bin/oc run "explain this repo"    # arguments passed to opencode
bin/oc shell                      # interactive bash inside the container
bin/oc exec -- git status         # run any command
bin/oc exec -- npm test           # ...including project tools
bin/oc paths                      # show the workspace and local folders in use
bin/oc init                       # create .env and local folders, build the image
bin/oc build                      # rebuild after changing the Dockerfile
bin/oc update                     # alias for build: fetch the latest versions now
bin/oc help                       # help
```

To work on another folder without changing directory:

```bash
bin/oc --workspace ~/projects/my-project
# or
WORKSPACE=~/projects/my-project bin/oc
```

## Options

Options go **before the command** and override environment variables. Every
option that takes a value also supports the `--name=value` form.

| Option | Default | Meaning |
| --- | --- | --- |
| `-c, --cpus N` | none | CPU limit (e.g. `2`, `1.5`, `0.5`) |
| `-m, --memory SIZE` | none | memory limit (e.g. `4g`, `512m`) |
| `--image NAME` | `opencode-devbox:latest` | image name/tag |
| `--workspace DIR` | `$PWD` | host folder mounted in `/workspace` |
| `--box-dir DIR` | `$WORKSPACE/.opencode-box` | local folder for config/cache/tools |
| `-p, --port SPEC` | – | publish a port (e.g. `4096:4096`), repeatable |
| `-v, --mount SPEC` | – | extra bind mount (e.g. `~/data:/data:ro`), repeatable |
| `--docker-arg ARG` | – | extra argument for `docker run`, repeatable |
| `--env-file FILE` | – | extra environment file, repeatable |
| `--docker-socket` | off | mount `/var/run/docker.sock` |
| `--no-docker-socket` | – | do not mount it (default) |
| `-h, --help` | – | show help |
| `--` | – | everything after it is passed to opencode |

Examples:

```bash
bin/oc -c 2 -m 4g                     # TUI with 2 CPUs and 4 GB of RAM
bin/oc --cpus 0.5 --memory 1g shell   # limits for the shell too
bin/oc --port 4096:4096               # publish the Web UI port
bin/oc --mount ~/dataset:/dataset:ro  # extra read-only data
bin/oc --workspace ~/other-project    # work on another folder
bin/oc --box-dir ~/.cache/oc-box      # keep state outside the project
bin/oc -- --server http://localhost:4096   # flags passed directly to opencode
```

The parser stops at the first argument that is not a `bin/oc` option: from
there on everything is passed to `opencode`. So `bin/oc --server ...` works too;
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
| `~/.gitconfig`, `~/.ssh` | same, **read-only** | if present (`bin/oc` only) |
| `$SSH_AUTH_SOCK` | `/tmp/ssh-agent.sock` | SSH agent forwarding (`bin/oc` only) |

Each project therefore has its own isolated OpenCode installation: the host
setup is never touched. `.opencode-box/` is created on first launch with a
`.gitignore` (`*`) inside, so it does not pollute the repository.

If you prefer to keep the state elsewhere (for example because the database can
grow to hundreds of MB):

```bash
bin/oc --box-dir ~/.local/state/opencode-box
# or
OC_BOX_DIR=~/.local/state/opencode-box bin/oc
```

To share the login between multiple projects, copy `.opencode-box/data` from one
project to another.

## API keys and variables

Provider API keys go in the `.env` file in the root of this repository. If the
file does not exist yet, you can start from the template:

```bash
cp .env.example .env
```

If `bin/oc init` already created it, add the keys to that file. For example:

```bash
ANTHROPIC_API_KEY=sk-ant-...
OPENAI_API_KEY=sk-...
OPENROUTER_API_KEY=sk-or-...
```

`bin/oc` automatically passes that file to the container, so the keys are
available both in the TUI and in `bin/oc shell`. `docker compose` reads it too.

Environment variables supported by `bin/oc` (equivalent to the options):

| Variable | Option | Default | Meaning |
| --- | --- | --- | --- |
| `OC_IMAGE` | `--image` | `opencode-devbox:latest` | image name/tag |
| `OC_CPUS` | `-c, --cpus` | none | CPU limit |
| `OC_MEMORY` | `-m, --memory` | none | memory limit |
| `OC_DOCKER_ARGS` | `--docker-arg` | – | extra arguments for `docker run` |
| `OC_DOCKER_SOCKET` | `--docker-socket` | `0` | mount `/var/run/docker.sock` |
| `WORKSPACE` | `--workspace` | `$PWD` | host folder mounted in `/workspace` |
| `OC_BOX_DIR` | `--box-dir` | `$WORKSPACE/.opencode-box` | local folder for config/cache/tools |
| `OC_UPDATE_INTERVAL` | – | `86400` | seconds between OpenCode version checks (`off` to disable) |

## Resource limits (CPU and memory)

By default the container can use all host resources. To limit it, use `--cpus`
and `--memory` (or the `OC_CPUS` / `OC_MEMORY` variables):

```bash
bin/oc --cpus 2 --memory 4g               # TUI with 2 CPUs and 4 GB of RAM
bin/oc -c 1 -m 1g exec -- npm test        # applies to any subcommand
OC_CPUS=2 OC_MEMORY=4g bin/oc             # same effect via the environment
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

## Installing tools in the container

OpenCode can install what it needs directly inside the container: just ask in
the prompt (for example "install ripgrep and jq and use jq to filter this JSON"),
or do it manually from `bin/oc shell`:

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
section) and rebuild with `bin/oc build`.

## docker compose alternative

```bash
cp .env.example .env       # set the correct WORKSPACE, USER_ID and GROUP_ID
bin/oc init                # create the local folders (.opencode-box)
docker compose build
docker compose run --rm devbox            # start opencode
docker compose run --rm devbox bash       # shell
docker compose run --rm devbox git status # command
```

Compose uses `WORKSPACE` from `.env` as the folder mounted in `/workspace` and
as the base for `.opencode-box/`; `OC_CPUS` and `OC_MEMORY` in `.env` apply the
resource limits. Set `WORKSPACE` to the path of the project you want to work on
(`.` if the project is this repository). Unlike `bin/oc`, the compose setup does
not mount `~/.gitconfig`, `~/.ssh` or the SSH agent: if you need them, add the
volumes to `compose.yaml`.

## Docker inside the container (optional)

To use `docker`/`docker compose` from inside the container, you need the host
socket:

```bash
bin/oc --docker-socket shell     # equivalent to OC_DOCKER_SOCKET=1 bin/oc shell
```

The socket gives the container root privileges on the host: use it only if you
really need it. The `docker` CLI is not included in the image; install it for the
session with `sudo apt-get install -y docker.io` (or add it to the `Dockerfile`
if you always need it) and rebuild with `bin/oc build`.

## Customizing and updating the image

Add the packages you need to the `Dockerfile` (*base essentials* section), then
rebuild:

```bash
bin/oc build --no-cache
```

The base is the latest `debian:stable-slim` and OpenCode is the standalone binary
downloaded from the `latest` endpoint. The build also runs `apt-get update` and
`apt-get upgrade`, so it applies the available Debian base updates. With
`bin/oc`, every build uses `--pull` and a `CACHE_BUST` that invalidates the
OpenCode layer, so it picks up the versions available at that moment.

`bin/oc` checks once a day (86400 seconds) whether a new OpenCode version has
been published. The check only reads the release metadata, and the image is
rebuilt **only if the remote version differs** from the installed one; if the
versions match, no rebuild happens. On a network or build error it keeps using
the existing image.

To force an update immediately:

```bash
bin/oc update          # alias for build: fetch the latest version now
bin/oc build --no-cache
```

To disable automatic checks:

```bash
OC_UPDATE_INTERVAL=off bin/oc
```

To check on every launch (useful for testing):

```bash
OC_UPDATE_INTERVAL=0 bin/oc
```

Changes to the `Dockerfile` and Debian base updates are not applied
automatically until a new OpenCode version is released: in those cases run
`bin/oc build`.

With `docker compose`, updates must be triggered manually:

```bash
docker compose build --pull --no-cache
```

`stable-slim` follows the current Debian stable release, so a rebuild may move
to a new OS release. For a reproducible base, replace the `FROM` line with the
explicit codename, for example `debian:trixie-slim`.

The `bin/oc help` command lists all available options (`--cpus`, `--memory`,
`--port`, `--mount`, `--workspace`, `--box-dir`, `--docker-arg`, `--env-file`,
`--docker-socket`, …).

## Repository structure

```text
.
├── bin/oc            # wrapper: build, launch, shell, exec, paths
├── Dockerfile        # Debian slim image + standalone OpenCode
├── compose.yaml      # Docker Compose alternative
├── .env.example      # template for UID/GID, workspace and API keys
├── README.md         # English documentation (default)
└── README.it.md      # Italian documentation
```

## Notes and troubleshooting

- **Docker is not responding** → start Docker Desktop (or the daemon): `bin/oc` checks it and reports the problem.
- **Files have the wrong owner (Linux)** → rebuild with the correct UIDs. With `bin/oc`, `bin/oc build` automatically uses the host's `id -u`/`id -g`; with compose, set `USER_ID` and `GROUP_ID` in `.env`.
- **A tool "disappears" after a restart** → it was an apt package: add it to the `Dockerfile` or reinstall it for the session. Packages in `~/.local` (npm/pipx) persist.
- **The container uses too much RAM/CPU** → use `bin/oc --cpus 2 --memory 4g` (or `OC_CPUS`/`OC_MEMORY`, see [Resource limits](#resource-limits-cpu-and-memory)).
- **Strange characters/colors in the TUI** → set `TERM=xterm-256color` (already done) and use a terminal with 256-color support.
- **Web UI / server unreachable** → networking is isolated in the container; publish the port, e.g. `bin/oc --port 4096:4096`.
- **Local state too large / needs sharing** → use `--box-dir /shared/path` (or `OC_BOX_DIR=...`); the database in `.opencode-box/data` can grow to hundreds of MB.
- **The image does not update by itself** → automatic rebuilds only happen when a new OpenCode version is released; for `Dockerfile` changes or Debian base updates use `bin/oc build`.
- **You want to start from scratch** → delete the project's `.opencode-box/` folder (you lose login, sessions and tools installed for that project).
