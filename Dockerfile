# syntax=docker/dockerfile:1
#
# Minimal OpenCode dev box.
#
# Adds OpenCode to a base image selected at build time (default: Debian slim).
# It does not install development toolchains: install them inside the container
# when needed, or choose a base image that already includes them.
#
# The base can be any Linux image with a POSIX shell and a libc compatible with
# the OpenCode binary. The setup tries apt, apk, dnf and yum; if it finds no
# package manager, it leaves the base unchanged.
#
# OpenCode is downloaded in a separate Debian stage, so the base does not need
# curl or tar.
#
# The internal user uses the host UID/GID (build args), so files written to
# /workspace stay owned by the host user. If the UID already exists in the base
# (for example node:22), it is reused.
#
# The selected base is stored in the org.opencode-devbox.base-image label.
# `oc` uses it as a fallback when the project settings are not available.

ARG BASE_IMAGE=debian:stable-slim

# ------------------------------------------------------- download OpenCode
FROM debian:stable-slim AS opencode-fetcher

ARG TARGETARCH
ARG CACHE_BUST=0

RUN set -eux; \
    : "${CACHE_BUST}"; \
    apt-get update; \
    apt-get install -y --no-install-recommends ca-certificates curl tar; \
    rm -rf /var/lib/apt/lists/*; \
    arch="${TARGETARCH:-$(dpkg --print-architecture)}"; \
    case "${arch}" in \
      amd64) oc_arch="x64" ;; \
      arm64) oc_arch="arm64" ;; \
      *) echo "Unsupported architecture: ${arch}" >&2; exit 1 ;; \
    esac; \
    url="https://opencode.ai/update/api/latest/cli/opencode/opencode-linux-${oc_arch}.tar.gz"; \
    curl -fsSLo /tmp/opencode.tar.gz "${url}"; \
    mkdir -p /out; \
    tar -xzf /tmp/opencode.tar.gz -C /out opencode; \
    rm -f /tmp/opencode.tar.gz; \
    chmod 0755 /out/opencode

# ------------------------------------------------------------ final image
FROM ${BASE_IMAGE}

ARG BASE_IMAGE
ARG USER_ID=1000
ARG GROUP_ID=1000
ARG USER_NAME=dev
ARG TZ=Europe/Rome

USER root

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    TZ=${TZ} \
    HOME=/home/${USER_NAME} \
    TERM=xterm-256color \
    NPM_CONFIG_UPDATE_NOTIFIER=false \
    NPM_CONFIG_FUND=false \
    PATH=/home/${USER_NAME}/.local/bin:$PATH

WORKDIR /workspace

# ------------------------------------------------------------ base packages
# Packages are selected from the available package manager. If the base has
# none, the base is expected to provide the required tools already.
RUN set -eux; \
    if command -v apt-get >/dev/null 2>&1; then \
      export DEBIAN_FRONTEND=noninteractive; \
      apt-get update; \
      apt-get upgrade -y; \
      apt-get install -y --no-install-recommends \
        ca-certificates curl git openssh-client sudo tar bash; \
      rm -rf /var/lib/apt/lists/*; \
    elif command -v apk >/dev/null 2>&1; then \
      apk upgrade --no-cache; \
      apk add --no-cache ca-certificates curl git openssh-client sudo tar bash shadow; \
    elif command -v dnf >/dev/null 2>&1; then \
      dnf upgrade -y; \
      dnf install -y ca-certificates curl git openssh-clients sudo tar bash shadow-utils; \
      dnf clean all; \
    elif command -v yum >/dev/null 2>&1; then \
      yum update -y; \
      yum install -y ca-certificates curl git openssh-clients sudo tar bash shadow-utils; \
      yum clean all; \
    else \
      echo "Warning: no supported package manager; the base must provide ca-certificates, curl, git, openssh-client, sudo, tar and bash" >&2; \
    fi

# --------------------------------------------------------------- dev user
RUN set -eux; \
    if command -v useradd >/dev/null 2>&1; then \
      group_name="$(grep "^[^:]*:[^:]*:${GROUP_ID}:" /etc/group 2>/dev/null | cut -d: -f1 | head -n1 || true)"; \
      if [ -z "${group_name}" ]; then \
        groupadd --gid "${GROUP_ID}" "${USER_NAME}" 2>/dev/null || true; \
        group_name="$(grep "^[^:]*:[^:]*:${GROUP_ID}:" /etc/group 2>/dev/null | cut -d: -f1 | head -n1 || true)"; \
      fi; \
      [ -n "${group_name}" ] || group_name="$(id -gn)"; \
      if ! grep -q "^${USER_NAME}:" /etc/passwd 2>/dev/null; then \
        useradd --uid "${USER_ID}" --gid "${group_name}" --non-unique \
          --create-home --shell /bin/bash "${USER_NAME}" 2>/dev/null \
        || useradd --uid "${USER_ID}" --gid "${group_name}" --non-unique \
          --create-home --shell /bin/sh "${USER_NAME}"; \
      fi; \
      if [ -d /etc/sudoers.d ] && grep -q "^${USER_NAME}:" /etc/passwd 2>/dev/null; then \
        printf '%s,#%s ALL=(ALL) NOPASSWD:ALL\n' "${USER_NAME}" "${USER_ID}" \
          > "/etc/sudoers.d/${USER_NAME}"; \
        chmod 0440 "/etc/sudoers.d/${USER_NAME}"; \
      fi; \
    elif command -v adduser >/dev/null 2>&1; then \
      group_name="$(grep "^[^:]*:[^:]*:${GROUP_ID}:" /etc/group 2>/dev/null | cut -d: -f1 | head -n1 || true)"; \
      if [ -z "${group_name}" ] && command -v addgroup >/dev/null 2>&1; then \
        addgroup -g "${GROUP_ID}" "${USER_NAME}" 2>/dev/null || true; \
        group_name="$(grep "^[^:]*:[^:]*:${GROUP_ID}:" /etc/group 2>/dev/null | cut -d: -f1 | head -n1 || true)"; \
      fi; \
      if ! grep -q "^${USER_NAME}:" /etc/passwd 2>/dev/null; then \
        adduser -D -u "${USER_ID}" ${group_name:+-G "${group_name}"} \
          -h "/home/${USER_NAME}" -s /bin/sh "${USER_NAME}" 2>/dev/null || true; \
      fi; \
    else \
      echo "Warning: useradd/adduser not available; using numeric UID/GID" >&2; \
    fi; \
    mkdir -p "${HOME}/.config/opencode" \
      "${HOME}/.local/share/opencode" \
      "${HOME}/.local/state/opencode" \
      "${HOME}/.cache/opencode" \
      "${HOME}/.local/bin"; \
    printf 'prefix=%s/.local\n' "${HOME}" > "${HOME}/.npmrc"; \
    chown -R "${USER_ID}:${GROUP_ID}" "${HOME}" /workspace; \
    if command -v git >/dev/null 2>&1; then \
      git config --system --add safe.directory '*'; \
    fi

# ------------------------------------------------------------------ OpenCode
COPY --from=opencode-fetcher /out/opencode /usr/local/bin/opencode

USER ${USER_ID}:${GROUP_ID}

RUN /usr/local/bin/opencode --version \
 || { echo "OpenCode cannot run on this base: incompatible libc or missing dependencies" >&2; exit 1; }

ENTRYPOINT []
CMD ["opencode"]

LABEL org.opencontainers.image.title="opencode-devbox" \
      org.opencontainers.image.description="Minimal dev box with the latest OpenCode version" \
      org.opencontainers.image.source="https://opencode.ai" \
      org.opencontainers.image.base.name="${BASE_IMAGE}" \
      org.opencode-devbox.base-image="${BASE_IMAGE}"
