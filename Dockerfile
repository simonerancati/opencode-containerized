# syntax=docker/dockerfile:1
#
# Dev box minimale per OpenCode.
#
# Contiene solo l'ultima versione di OpenCode su una base Debian slim: nessun
# tool di sviluppo preinstallato. Gli altri strumenti si installano quando
# servono, direttamente dentro il container (OpenCode stesso può farlo con
# `sudo apt-get`, `npm -g`, `pipx`, ecc.).
#
# Le installazioni fatte in ~/.local sopravvivono ai riavvii perché la cartella
# è montata dall'host (vedi bin/oc e compose.yaml); i pacchetti apt invece
# valgono solo per la sessione corrente.
#
# L'utente interno viene creato con UID/GID dell'host (build args) così i file
# scritti in /workspace restano di proprietà dell'utente host.

FROM node:24-bookworm-slim

ARG USER_ID=1000
ARG GROUP_ID=1000
ARG USER_NAME=dev
ARG OPENCODE_VERSION=latest
ARG TZ=Europe/Rome

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    TZ=${TZ} \
    HOME=/home/${USER_NAME} \
    TERM=xterm-256color \
    NPM_CONFIG_UPDATE_NOTIFIER=false \
    NPM_CONFIG_FUND=false \
    PATH=/home/${USER_NAME}/.local/bin:$PATH

# ------------------------------------------------------------ base essenziale
# curl + ca-certificates: per scaricare/installare qualsiasi cosa.
# git + openssh-client: per lavorare su repository e push via SSH.
# sudo: permette a OpenCode di installare pacchetti di sistema quando servono.
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      ca-certificates curl git openssh-client sudo \
 && rm -rf /var/lib/apt/lists/*

# --------------------------------------------------------------- utente dev
RUN set -eux; \
    userdel -r node 2>/dev/null || true; \
    groupdel node 2>/dev/null || true; \
    if getent group "${GROUP_ID}" >/dev/null; then \
      group_name="$(getent group "${GROUP_ID}" | cut -d: -f1)"; \
    else \
      groupadd --gid "${GROUP_ID}" "${USER_NAME}"; \
      group_name="${USER_NAME}"; \
    fi; \
    useradd --uid "${USER_ID}" --gid "${group_name}" --create-home \
      --shell /bin/bash "${USER_NAME}"; \
    usermod -aG sudo "${USER_NAME}"; \
    echo "${USER_NAME} ALL=(ALL) NOPASSWD:ALL" > "/etc/sudoers.d/${USER_NAME}"; \
    chmod 0440 "/etc/sudoers.d/${USER_NAME}"; \
    printf 'prefix=%s/.local\n' "${HOME}" > "${HOME}/.npmrc"; \
    mkdir -p "${HOME}/.config/opencode" "${HOME}/.local/share/opencode" \
      "${HOME}/.local/state/opencode" "${HOME}/.cache/opencode" "${HOME}/.local/bin"; \
    chown -R "${USER_ID}:${GROUP_ID}" "${HOME}"; \
    git config --system --add safe.directory '*'

# ---------------------------------------------------------------- OpenCode
# `latest` = ultima versione pubblicata su npm. npm scarica tutte le varianti
# di piattaforma dell'installer: dopo il postinstall teniamo solo il binario
# linux dell'architettura corrente, così l'immagine resta minima.
RUN npm install -g --prefix /usr/local --cache /tmp/npm-cache \
      --no-fund --no-audit "@opencode/cli@${OPENCODE_VERSION}" \
 && rm -rf /tmp/npm-cache \
 && arch="$(node -p 'process.arch')" \
 && pkgs="/usr/local/lib/node_modules/@opencode/cli/node_modules/@opencode" \
 && if [ -d "$pkgs" ]; then \
      find "$pkgs" -mindepth 1 -maxdepth 1 -type d ! -name "cli-linux-${arch}" -exec rm -rf {} +; \
    fi \
 && opencode --version

# ------------------------------------------------------------------ runtime
WORKDIR /workspace
RUN mkdir -p /workspace && chown "${USER_ID}:${GROUP_ID}" /workspace

USER ${USER_NAME}

LABEL org.opencontainers.image.title="opencode-devbox" \
      org.opencontainers.image.description="Dev box minimale con l'ultima versione di OpenCode" \
      org.opencontainers.image.source="https://opencode.ai"

CMD ["opencode"]
