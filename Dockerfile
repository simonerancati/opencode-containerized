# syntax=docker/dockerfile:1
#
# Dev box minimale per OpenCode.
#
# Contiene solo l'ultima versione di OpenCode su una base Debian slim: nessun
# tool di sviluppo preinstallato. Gli altri strumenti si installano quando
# servono, direttamente dentro il container (con `sudo apt-get`, oppure con
# `npm -g`/`pipx` dopo aver installato il relativo runtime).
#
# Le installazioni fatte in ~/.local sopravvivono ai riavvii perché la cartella
# è montata dall'host (vedi bin/oc e compose.yaml); i pacchetti apt invece
# valgono solo per la sessione corrente.
#
# L'utente interno viene creato con UID/GID dell'host (build args) così i file
# scritti in /workspace restano di proprietà dell'utente host.
#
# La base è Debian slim pura: Node.js non è incluso, OpenCode è un binario
# standalone.
#
# `stable-slim` segue la stable corrente di Debian (oggi trixie). Non esiste un
# tag `latest-slim`: per una base fissa usa `debian:trixie-slim` (o
# `debian:bookworm-slim`), così un rebuild non cambia sistema operativo.

FROM debian:stable-slim

ARG USER_ID=1000
ARG GROUP_ID=1000
ARG USER_NAME=dev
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
# apt-get upgrade: applica gli aggiornamenti della base Debian disponibili al
# momento della build (il layer viene rifatto quando cambia la base o si usa
# --no-cache).
# curl + ca-certificates: per scaricare/installare qualsiasi cosa.
# git + openssh-client: per lavorare su repository e push via SSH.
# sudo: permette a OpenCode di installare pacchetti di sistema quando servono.
# tar: per estrarre il binario standalone di OpenCode.
RUN apt-get update \
 && apt-get upgrade -y \
 && apt-get install -y --no-install-recommends \
      ca-certificates curl git openssh-client sudo tar \
 && rm -rf /var/lib/apt/lists/*

# --------------------------------------------------------------- utente dev
RUN set -eux; \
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
# Binario nativo standalone: non serve Node.js né npm. L'URL punta sempre
# all'ultima release pubblicata; CACHE_BUST invalida il layer a ogni build così
# non si riusa un binario vecchio dalla cache di Docker.
ARG CACHE_BUST=0
RUN set -eux; \
    : "${CACHE_BUST}"; \
    arch="$(dpkg --print-architecture)"; \
    case "${arch}" in \
      amd64) oc_arch="x64" ;; \
      arm64) oc_arch="arm64" ;; \
      *) echo "Architettura non supportata: ${arch}" >&2; exit 1 ;; \
    esac; \
    url="https://opencode.ai/update/api/latest/cli/opencode/opencode-linux-${oc_arch}.tar.gz"; \
    curl -fsSLo /tmp/opencode.tar.gz "${url}"; \
    tar -xzf /tmp/opencode.tar.gz -C /usr/local/bin opencode; \
    rm -f /tmp/opencode.tar.gz; \
    chmod 0755 /usr/local/bin/opencode; \
    opencode --version

# ------------------------------------------------------------------ runtime
WORKDIR /workspace
RUN mkdir -p /workspace && chown "${USER_ID}:${GROUP_ID}" /workspace

USER ${USER_NAME}

LABEL org.opencontainers.image.title="opencode-devbox" \
      org.opencontainers.image.description="Dev box minimale con l'ultima versione di OpenCode" \
      org.opencontainers.image.source="https://opencode.ai"

CMD ["opencode"]
