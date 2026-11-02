# OpenCode Dev Box

[English](README.md) | **Italiano**

Un modo semplice per eseguire [OpenCode](https://opencode.ai) in un container
Docker, lavorando direttamente sui file del progetto che si trova sull'host.

L'immagine parte da Debian slim e contiene OpenCode e pochi strumenti di base
(`ca-certificates`, `curl`, `git`, `openssh-client`, `sudo`, `tar`). Tutto il
resto si installa dentro il container quando serve, senza toccare
l'installazione dell'host.

Repository: <https://github.com/simonerancati/opencode-containerized>

## Caratteristiche

- **OpenCode pronto all'uso**: il binario standalone viene scaricato durante la
  build, senza dover installare nulla sull'host.
- **Stato isolato per progetto**: configurazione, login, sessioni, cache e tool
  installati a runtime restano in `.opencode-box/` dentro il progetto.
- **File con i tuoi permessi**: l'utente interno al container usa lo stesso
  UID/GID dell'host.
- **Limiti di risorse opzionali**: CPU, memoria, porte e mount aggiuntivi
  configurabili da riga di comando.
- **Aggiornamento automatico**: `bin/oc` confronta la versione di OpenCode
  installata con l'ultima pubblicata e ricostruisce l'immagine solo quando esce
  una nuova release, mantenendo quella precedente se la build fallisce.
- **Due modi d'uso**: lo script `bin/oc` oppure `docker compose`.

## Prerequisiti

- Docker (Docker Desktop su macOS/Windows, Docker Engine su Linux) con il daemon
  attivo.
- `git`, per clonare il repository.
- `curl` oppure `wget`, usati da `bin/oc` per controllare le nuove versioni di
  OpenCode.
- Architettura `amd64` o `arm64`.
- Un terminale con supporto ai 256 colori.

## Installazione

```bash
git clone https://github.com/simonerancati/opencode-containerized.git opencode-devbox
cd opencode-devbox
chmod +x bin/oc          # se il bit eseguibile non è arrivato con il clone
```

## Avvio rapido

Dalla cartella del progetto su cui vuoi lavorare:

```bash
cd /percorso/del/tuo/progetto

/percorso/del/opencode-devbox/bin/oc init   # crea .env e .opencode-box, builda l'immagine
/percorso/del/opencode-devbox/bin/oc        # avvia OpenCode sulla cartella corrente
```

In alternativa, aggiungi `bin/oc` al `PATH` (o crea un alias) e usa `oc` da
qualsiasi progetto:

```bash
oc init
oc
```

Al primo avvio, dentro OpenCode, usa `/connect` per accedere a un provider. Le
credenziali vengono salvate in `.opencode-box/data` della cartella del progetto,
quindi restano disponibili per i container successivi lanciati da lì.

`bin/oc init` crea anche il file `.env` nella root di questo repository, se non
esiste già. Quel file contiene le impostazioni usate da `bin/oc` e da
`docker compose` (vedi [API key e variabili](#api-key-e-variabili)).

## Comandi

```bash
bin/oc                            # TUI di OpenCode (monta $PWD in /workspace)
bin/oc run "spiega questo repo"   # argomenti passati a opencode
bin/oc shell                      # bash interattiva nel container
bin/oc exec -- git status         # esegue un comando qualsiasi
bin/oc exec -- npm test           # ...anche tool del progetto
bin/oc paths                      # mostra workspace e cartelle locali usate
bin/oc init                       # crea .env e cartelle locali, builda l'immagine
bin/oc build                      # rebuild dopo aver modificato il Dockerfile
bin/oc update                     # alias di build: prende subito le ultime versioni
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
Ogni opzione che accetta un valore ha anche la forma `--nome=valore`.

| Opzione | Default | Significato |
| --- | --- | --- |
| `-c, --cpus N` | nessuno | limite di CPU (es. `2`, `1.5`, `0.5`) |
| `-m, --memory SIZE` | nessuno | limite di memoria (es. `4g`, `512m`) |
| `--image NAME` | `opencode-devbox:latest` | nome/tag dell'immagine |
| `--workspace DIR` | `$PWD` | cartella host montata in `/workspace` |
| `--box-dir DIR` | `$WORKSPACE/.opencode-box` | cartella locale per config/cache/tool |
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
bin/oc -- --server http://localhost:4096   # flag passati direttamente a opencode
```

Il parser si ferma al primo argomento che non è un'opzione di `bin/oc`: da lì in
poi tutto viene passato a `opencode`. Quindi anche `bin/oc --server ...`
funziona; usa `--` quando vuoi essere esplicito.

## Dove finiscono i file

Il container usa sempre `/workspace` come directory di lavoro. Configurazione,
login, sessioni e cache di OpenCode restano in una cartella locale al progetto,
non in `~/.config/opencode` o `~/.local/share/opencode` dell'host. `$BOX_DIR` è
la cartella locale scelta con `--box-dir`/`OC_BOX_DIR` (default:
`$WORKSPACE/.opencode-box`):

| Host | Container | Note |
| --- | --- | --- |
| `$WORKSPACE` (default: `$PWD`) | `/workspace` | codice + workdir del container |
| `$BOX_DIR/config` | `/home/dev/.config/opencode` | configurazione, agenti, skill |
| `$BOX_DIR/local` | `/home/dev/.local` | tool installati a runtime (npm, pipx, uv) |
| `$BOX_DIR/data` | `/home/dev/.local/share/opencode` | login, sessioni, database |
| `$BOX_DIR/state` | `/home/dev/.local/state/opencode` | stato e log del servizio |
| `$BOX_DIR/cache` | `/home/dev/.cache/opencode` | cache |
| `~/.gitconfig`, `~/.ssh` | idem, **sola lettura** | se esistono (solo con `bin/oc`) |
| `$SSH_AUTH_SOCK` | `/tmp/ssh-agent.sock` | inoltro dell'agent SSH (solo con `bin/oc`) |

Ogni progetto ha quindi il suo OpenCode isolato: l'installazione dell'host non
viene toccata. `.opencode-box/` viene creata al primo avvio con dentro un
`.gitignore` (`*`), così non sporca il repository.

Se preferisci tenere lo stato altrove (per esempio perché il database può
crescere fino a centinaia di MB):

```bash
bin/oc --box-dir ~/.local/state/opencode-box
# oppure
OC_BOX_DIR=~/.local/state/opencode-box bin/oc
```

Per condividere il login tra più progetti, copia `.opencode-box/data` da un
progetto all'altro.

## API key e variabili

Le API key dei provider vanno nel file `.env` nella root di questo repository.
Se il file non esiste ancora, puoi partire dal modello:

```bash
cp .env.example .env
```

Se invece `bin/oc init` lo ha già creato, aggiungi le chiavi a quel file. Per
esempio:

```bash
ANTHROPIC_API_KEY=sk-ant-...
OPENAI_API_KEY=sk-...
OPENROUTER_API_KEY=sk-or-...
```

`bin/oc` passa automaticamente quel file al container, quindi le chiavi sono
disponibili sia nella TUI sia in `bin/oc shell`. Anche `docker compose` lo legge.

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
| `OC_UPDATE_INTERVAL` | – | `86400` | secondi tra un controllo della versione di OpenCode e l'altro (`off` per disattivare) |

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

OpenCode può installare ciò che gli serve direttamente nel container: basta
chiederglielo nel prompt (per esempio «installa ripgrep e jq e usa jq per
filtrare questo JSON»), oppure farlo a mano da `bin/oc shell`:

```bash
# dentro il container
sudo apt-get update && sudo apt-get install -y ripgrep jq make python3 python3-venv
sudo apt-get install -y nodejs npm   # per usare tool npm
npm install -g typescript eslint
sudo apt-get install -y pipx
pipx install ruff
```

Cosa sopravvive alla chiusura del container:

| Installazione | Persiste? |
| --- | --- |
| `npm install -g ...` (prefix `~/.local`) | ✅ in `.opencode-box/local` |
| `pipx install ...`, `uv tool install ...` | ✅ in `.opencode-box/local` |
| `sudo apt-get install ...` | ❌ solo per la sessione corrente |

I pacchetti installati in `~/.local` restano, ma il runtime che li esegue
(per esempio `node` o `python`) va reinstallato se era arrivato via `apt`. Per
avere stabilmente un pacchetto di sistema, aggiungilo al `Dockerfile` (sezione
*base essenziale*) e ricostruisci con `bin/oc build`.

## Alternativa con docker compose

```bash
cp .env.example .env       # imposta WORKSPACE, USER_ID e GROUP_ID corretti
bin/oc init                # crea le cartelle locali (.opencode-box)
docker compose build
docker compose run --rm devbox            # avvia opencode
docker compose run --rm devbox bash       # shell
docker compose run --rm devbox git status # comando
```

Compose usa `WORKSPACE` dal `.env` come cartella montata in `/workspace` e come
base per `.opencode-box/`; `OC_CPUS` e `OC_MEMORY` nel `.env` applicano i limiti
di risorse. Imposta `WORKSPACE` al percorso del progetto su cui vuoi lavorare
(`.` se il progetto è questo repository). A differenza di `bin/oc`, la
configurazione compose non monta `~/.gitconfig`, `~/.ssh` né l'agent SSH: se
servono, aggiungi i volumi in `compose.yaml`.

## Docker dentro il container (facoltativo)

Per usare `docker`/`docker compose` dal container serve il socket dell'host:

```bash
bin/oc --docker-socket shell     # equivalente a OC_DOCKER_SOCKET=1 bin/oc shell
```

Il socket dà al container i privilegi di root sull'host: usalo solo se ti serve
davvero. La CLI `docker` non è inclusa nell'immagine; installala nella sessione
con `sudo apt-get install -y docker.io` (o aggiungila al `Dockerfile` se ti
serve sempre) e ricostruisci con `bin/oc build`.

## Personalizzare e aggiornare l'immagine

Aggiungi i pacchetti che ti servono nel `Dockerfile` (sezione *base essenziale*),
poi ricostruisci:

```bash
bin/oc build --no-cache
```

La base è l'ultima `debian:stable-slim` e OpenCode è il binario standalone
scaricato dall'endpoint `latest`. La build esegue anche `apt-get update` e
`apt-get upgrade`, quindi applica gli aggiornamenti disponibili della base
Debian. Con `bin/oc`, ogni build usa `--pull` e un `CACHE_BUST` che invalida il
layer di OpenCode, così prende le versioni disponibili in quel momento.

`bin/oc` controlla una volta al giorno (86400 secondi) se è stata pubblicata una
nuova versione di OpenCode. Il controllo legge solo i metadati della release e
l'immagine viene ricostruita **solo se la versione remota è diversa** da quella
installata; se le versioni coincidono non viene fatto nessun rebuild. In caso di
errore di rete o di build continua a usare l'immagine esistente.

Per forzare subito l'aggiornamento:

```bash
bin/oc update          # alias di build, prende subito l'ultima versione
bin/oc build --no-cache
```

Per disattivare i controlli automatici:

```bash
OC_UPDATE_INTERVAL=off bin/oc
```

Per controllare a ogni avvio (utile per fare una prova):

```bash
OC_UPDATE_INTERVAL=0 bin/oc
```

Le modifiche al `Dockerfile` e gli aggiornamenti della base Debian non vengono
applicati automaticamente finché non esce una nuova versione di OpenCode: in
quei casi esegui `bin/oc build`.

Con `docker compose` l'aggiornamento va forzato a mano:

```bash
docker compose build --pull --no-cache
```

`stable-slim` segue la stable corrente di Debian, quindi un rebuild può passare
a una nuova release del sistema operativo. Per una base riproducibile, sostituisci
il `FROM` con la codename esplicita, ad esempio `debian:trixie-slim`.

Il comando `bin/oc help` elenca tutte le opzioni disponibili (`--cpus`,
`--memory`, `--port`, `--mount`, `--workspace`, `--box-dir`, `--docker-arg`,
`--env-file`, `--docker-socket`, …).

## Struttura del repository

```text
.
├── bin/oc            # wrapper: build, avvio, shell, exec, path
├── Dockerfile        # immagine Debian slim + OpenCode standalone
├── compose.yaml      # alternativa con Docker Compose
├── .env.example      # modello per UID/GID, workspace e API key
├── README.md         # documentazione in inglese (default)
└── README.it.md      # documentazione in italiano
```

## Note e risoluzione problemi

- **Docker non risponde** → avvia Docker Desktop (o il daemon): `bin/oc` controlla e te lo segnala.
- **File di proprietà sbagliata (Linux)** → ricostruisci con gli UID corretti. Con `bin/oc`, `bin/oc build` usa automaticamente `id -u`/`id -g` dell'host; con compose imposta `USER_ID` e `GROUP_ID` nel `.env`.
- **Un tool «sparisce» dopo il riavvio** → era un pacchetto apt: installalo nel `Dockerfile` o reinstalla nella sessione. Quelli in `~/.local` (npm/pipx) restano.
- **Il container consuma troppa RAM/CPU** → usa `bin/oc --cpus 2 --memory 4g` (o `OC_CPUS`/`OC_MEMORY`, vedi [Limiti di risorse](#limiti-di-risorse-cpu-e-memoria)).
- **Caratteri/colori strani nella TUI** → imposta `TERM=xterm-256color` (già fatto) e usa un terminale con supporto 256 colori.
- **Web UI / server non raggiungibile** → la rete è isolata nel container; pubblica la porta, es. `bin/oc --port 4096:4096`.
- **Stato locale troppo grande / da condividere** → usa `--box-dir /percorso/condiviso` (o `OC_BOX_DIR=...`); il database in `.opencode-box/data` può arrivare a centinaia di MB.
- **L'immagine non si aggiorna da sola** → il rebuild automatico avviene solo quando esce una nuova versione di OpenCode; per modifiche al `Dockerfile` o alla base Debian usa `bin/oc build`.
- **Vuoi ripartire da zero** → cancella `.opencode-box/` del progetto (perdi login, sessioni e tool installati di quel progetto).
