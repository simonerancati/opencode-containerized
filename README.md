# OpenCode Dev Box

Container Docker minimale con **solo OpenCode** (ultima versione), pronto per
lavorare su un progetto montato dall'host. Niente tool preinstallati: quello che
serve lo installa OpenCode stesso dentro il container, quando serve.

- Immagine sottile: Debian slim + Node + OpenCode, nient'altro.
- Stato isolato per progetto (config, login, sessioni, cache, tool installati).
- File creati nel container con lo stesso UID/GID dell'host.
- Nessuna installazione sull'host: basta Docker.

## Prerequisiti

- Docker (Docker Desktop su macOS/Windows, Docker Engine su Linux) con il daemon
  attivo.
- `git`, per clonare questo repository.
- Un terminale con supporto ai 256 colori.

## Installazione

```bash
git clone <url-di-questo-repository> opencode-devbox
cd opencode-devbox
chmod +x bin/oc          # se il bit eseguibile non è arrivato con il clone
```

## Avvio rapido

```bash
cd /percorso/del/tuo/progetto   # la cartella su cui vuoi lavorare

/percorso/del/opencode-devbox/bin/oc init   # genera .env e le cartelle locali, builda l'immagine
/percorso/del/opencode-devbox/bin/oc        # avvia OpenCode sulla cartella corrente
```

In alternativa, aggiungi `bin/oc` al `PATH` (o crea un alias) e usa `oc` da
qualsiasi progetto:

```bash
oc init
oc
```

Al primo avvio, dentro OpenCode, usa `/connect` per accedere a un provider: le
credenziali restano salvate in `.opencode-box/data` **della cartella del
progetto**, quindi valgono per i container successivi lanciati da lì.

## Comandi

```bash
bin/oc                            # TUI di OpenCode (monta $PWD in /workspace)
bin/oc run "spiega questo repo"   # argomenti passati a opencode
bin/oc shell                      # bash interattiva nel container
bin/oc exec -- git status         # esegue un comando qualsiasi
bin/oc exec -- npm test           # ...anche tool del progetto
bin/oc paths                      # mostra workspace e cartelle locali usate
bin/oc build                      # rebuild dopo aver modificato il Dockerfile
bin/oc help                       # aiuto
```

Per lavorare su un'altra cartella senza cambiare directory:

```bash
bin/oc --workspace ~/progetti/mio-progetto
# oppure
WORKSPACE=~/progetti/mio-progetto bin/oc
```

## Opzioni

Le opzioni vanno **prima del comando** e sovrascrivono le variabili d'ambiente.
Ogni opzione ha un `--nome=valore` equivalente e, dove indicato, una forma breve.

| Opzione | Default | Significato |
| --- | --- | --- |
| `-c, --cpus N` | nessuno | limite di CPU (es. `2`, `1.5`, `0.5`) |
| `-m, --memory SIZE` | nessuno | limite di memoria (es. `4g`, `512m`) |
| `--image NAME` | `opencode-devbox:latest` | nome/tag dell'immagine |
| `--workspace DIR` | `$PWD` | cartella host montata in `/workspace` |
| `--box-dir DIR` | `$WORKSPACE/.opencode-box` | cartella locale per config/cache/tool |
| `--opencode-version V` | `latest` | versione di `@opencode/cli` da installare |
| `-p, --port SPEC` | – | pubblica una porta (es. `4096:4096`), ripetibile |
| `-v, --mount SPEC` | – | bind mount extra (es. `~/dati:/dati:ro`), ripetibile |
| `--docker-arg ARG` | – | argomento extra per `docker run`, ripetibile |
| `--env-file FILE` | – | file di variabili aggiuntivo, ripetibile |
| `--docker-socket` | off | monta `/var/run/docker.sock` |
| `--no-docker-socket` | – | non montarlo (default) |
| `-h, --help` | – | mostra l'aiuto |
| `--` | – | tutto ciò che segue viene passato a opencode |

Esempi:

```bash
bin/oc -c 2 -m 4g                     # TUI con 2 CPU e 4 GB di RAM
bin/oc --cpus 0.5 --memory 1g shell   # limiti anche per la shell
bin/oc --port 4096:4096               # pubblica la porta della Web UI
bin/oc --mount ~/dataset:/dataset:ro  # dati extra in sola lettura
bin/oc --workspace ~/altro-progetto   # lavora su un'altra cartella
bin/oc --box-dir ~/.cache/oc-box      # stato fuori dal progetto
bin/oc --opencode-version 2.2.1 build # build con versione bloccata
bin/oc -- --server http://localhost:4096   # flag passati direttamente a opencode
```

Attenzione: se un flag non è tra quelli di `bin/oc`, viene passato a opencode
(quindi `bin/oc --server ...` funziona). Usa `--` quando vuoi essere esplicito.

## Limiti di risorse (CPU e memoria)

Di default il container può usare tutte le risorse dell'host. Per limitarlo, usa
`--cpus` e `--memory` (oppure le variabili `OC_CPUS` / `OC_MEMORY`):

```bash
bin/oc --cpus 2 --memory 4g               # TUI con 2 CPU e 4 GB di RAM
bin/oc -c 1 -m 1g exec -- npm test        # vale per qualsiasi sottocomando
OC_CPUS=2 OC_MEMORY=4g bin/oc             # stesso effetto via ambiente
```

I valori sono quelli accettati da `docker run --cpus` / `--memory`: CPU come
numero di core (anche frazionario), memoria con suffisso `b`, `k`, `m`, `g`.
Se una delle due non è impostata, quel limite non viene applicato.

Con `docker compose` i limiti si mettono nel `.env`:

```bash
OC_CPUS=2
OC_MEMORY=4g
```

e valgono per `docker compose run --rm devbox`.

## Installare tool nel container

OpenCode può installare da solo ciò che gli serve: basta chiederglielo nel
prompt (es. «installa ripgrep e jq e usa jq per filtrare questo JSON»), oppure
farlo a mano da `bin/oc shell`:

```bash
# dentro il container
sudo apt-get update && sudo apt-get install -y ripgrep jq make python3 python3-venv
npm install -g typescript eslint
pipx install ruff            # dopo aver installato pipx via apt
```

Cosa sopravvive alla chiusura del container:

| Installazione | Persiste? |
| --- | --- |
| `npm install -g ...` (prefix `~/.local`) | ✅ in `.opencode-box/local` |
| `pipx install ...`, `uv tool install ...` | ✅ in `.opencode-box/local` |
| `sudo apt-get install ...` | ❌ solo per la sessione corrente |

Per avere stabilmente un pacchetto di sistema, aggiungilo al `Dockerfile`
(sezione *base essenziale*) e ricostruisci con `bin/oc build`.

## Dove finiscono i file

Il container parte sempre con **workdir `/workspace`**, che è la cartella da cui
lanci il comando (`$PWD`). Config, login, sessioni e cache di OpenCode stanno in
una cartella locale al progetto, **non** in `~/.config/opencode` /
`~/.local/share/opencode` dell'host:

| Host | Container | Note |
| --- | --- | --- |
| `$PWD` (o `$WORKSPACE`) | `/workspace` | codice + workdir del container |
| `$PWD/.opencode-box/config` | `/home/dev/.config/opencode` | configurazione, agenti, skill |
| `$PWD/.opencode-box/local` | `/home/dev/.local` | tool installati a runtime (npm, pipx, uv) |
| `$PWD/.opencode-box/data` | `/home/dev/.local/share/opencode` | login, sessioni, database |
| `$PWD/.opencode-box/state` | `/home/dev/.local/state/opencode` | stato e log del servizio |
| `$PWD/.opencode-box/cache` | `/home/dev/.cache/opencode` | cache |
| `~/.gitconfig`, `~/.ssh` | idem, **sola lettura** | se esistono |
| `$SSH_AUTH_SOCK` | `/tmp/ssh-agent.sock` | inoltro dell'agent SSH |

Quindi ogni progetto ha il suo OpenCode isolato: l'installazione dell'host non
viene toccata. `.opencode-box/` viene creata al primo avvio con dentro un
`.gitignore` (`*`), così non sporca il repository.

Se preferisci tenere lo stato altrove (es. il database può crescere di centinaia
di MB):

```bash
bin/oc --box-dir ~/.local/state/opencode-box
# oppure
OC_BOX_DIR=~/.local/state/opencode-box bin/oc
```

Per condividere il login tra più progetti, copia `.opencode-box/data` da un
progetto all'altro.

## API key e variabili

Crea un `.env` (parti da `.env.example`) e metti le chiavi:

```bash
ANTHROPIC_API_KEY=sk-ant-...
OPENROUTER_API_KEY=sk-or-...
```

`bin/oc` e `docker compose` lo passano automaticamente al container. Le chiavi
vengono anche usate per l'ambiente dentro la shell (`bin/oc shell`).

Variabili d'ambiente supportate da `bin/oc` (equivalenti alle opzioni):

| Variabile | Opzione | Default | Significato |
| --- | --- | --- | --- |
| `OC_IMAGE` | `--image` | `opencode-devbox:latest` | nome/tag dell'immagine |
| `OC_CPUS` | `-c, --cpus` | nessuno | limite di CPU |
| `OC_MEMORY` | `-m, --memory` | nessuno | limite di memoria |
| `OC_DOCKER_ARGS` | `--docker-arg` | – | argomenti extra per `docker run` |
| `OC_DOCKER_SOCKET` | `--docker-socket` | `0` | monta `/var/run/docker.sock` |
| `WORKSPACE` | `--workspace` | `$PWD` | cartella host montata in `/workspace` |
| `OC_BOX_DIR` | `--box-dir` | `$WORKSPACE/.opencode-box` | cartella locale di config/cache/tool |
| `OPENCODE_VERSION` | `--opencode-version` | `latest` | versione di `@opencode/cli` da installare |

## Alternativa con docker compose

```bash
cp .env.example .env       # imposta USER_ID/GROUP_ID corretti
bin/oc init                # crea le cartelle locali (.opencode-box)
docker compose build
docker compose run --rm devbox            # avvia opencode
docker compose run --rm devbox bash       # shell
docker compose run --rm devbox git status # comando
```

Compose usa `WORKSPACE` dal `.env` come cartella montata in `/workspace` e come
base per `.opencode-box/`; `OC_CPUS` e `OC_MEMORY` nel `.env` applicano i limiti
di risorse.

## Docker dentro il container (facoltativo)

Per usare `docker`/`docker compose` dal container serve il socket dell'host:

```bash
bin/oc --docker-socket shell     # equivalente a OC_DOCKER_SOCKET=1 bin/oc shell
```

Il socket dà al container i privilegi di root sull'host: usalo solo se ti serve
davvero. L'immagine non include la CLI `docker`; installala al volo con
`sudo apt-get install -y docker.io` (o aggiungila al `Dockerfile` se ti serve
sempre) e ricostruisci con `bin/oc build`.

## Personalizzare l'immagine

Aggiungi i pacchetti che ti servono nel `Dockerfile` (sezione *base essenziale*),
poi:

```bash
bin/oc build --no-cache
```

L'immagine usa l'ultima versione di OpenCode (`OPENCODE_VERSION=latest`). Per
bloccarne una specifica:

```bash
OPENCODE_VERSION=2.2.1 bin/oc build        # solo per quel build
bin/oc --opencode-version 2.2.1 build      # equivalente
# oppure imposta OPENCODE_VERSION=2.2.1 in .env e ricostruisci
```

Per aggiornare OpenCode all'ultima versione:

```bash
bin/oc build --pull    # ricostruisce scaricando @opencode/cli@latest
```

Il comando `bin/oc help` elenca tutte le opzioni disponibili (`--cpus`,
`--memory`, `--port`, `--mount`, `--workspace`, `--box-dir`,
`--opencode-version`, `--docker-arg`, `--env-file`, `--docker-socket`, …).

## Note e risoluzione problemi

- **Docker non risponde** → avvia Docker Desktop (o il daemon): `bin/oc` controlla e te lo segnala.
- **File di proprietà sbagliata (Linux)** → ricostruisci passando gli UID giusti (`USER_ID=$(id -u) GROUP_ID=$(id -g)` nel `.env`), oppure `bin/oc build`.
- **Un tool «sparisce» dopo il riavvio** → era un pacchetto apt: installalo nel `Dockerfile` o reinstalla nella sessione. Quelli in `~/.local` (npm/pipx) restano.
- **Il container consuma troppa RAM/CPU** → usa `bin/oc --cpus 2 --memory 4g` (o `OC_CPUS`/`OC_MEMORY`, vedi [Limiti di risorse](#limiti-di-risorse-cpu-e-memoria)).
- **Caratteri/colori strani nella TUI** → imposta `TERM=xterm-256color` (già fatto) e usa un terminale con supporto 256 colori.
- **Web UI / server non raggiungibile** → la rete è isolata nel container; pubblica la porta, es. `bin/oc --port 4096:4096`.
- **Stato locale troppo grande / da condividere** → usa `--box-dir /percorso/condiviso` (o `OC_BOX_DIR=...`); il database in `.opencode-box/data` può arrivare a centinaia di MB.
- **Vuoi ripartire da zero** → cancella `.opencode-box/` del progetto (perdi login, sessioni e tool installati di quel progetto).
