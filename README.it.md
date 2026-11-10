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
- **Aggiornamento esplicito**: `oc update` ricostruisce l'immagine con
  l'ultima versione di OpenCode e gli aggiornamenti Debian. Nulla viene
  aggiornato automaticamente.
- **Due modi d'uso**: lo script `oc` oppure `docker compose`.

## Prerequisiti

- Docker (Docker Desktop su macOS/Windows, Docker Engine su Linux) con il daemon
  attivo.
- `git`, per clonare il repository.
- Architettura `amd64` o `arm64`.
- Un terminale con supporto ai 256 colori.

## Installazione

```bash
git clone https://github.com/simonerancati/opencode-containerized.git opencode-devbox
cd opencode-devbox
export PATH="$PWD/bin:$PATH"   # aggiungilo a ~/.bashrc o ~/.zshrc per renderlo permanente
```

## Avvio rapido

Dalla cartella del progetto su cui vuoi lavorare:

```bash
cd /percorso/del/tuo/progetto

oc init   # crea .env e .opencode-box, builda l'immagine
oc        # avvia OpenCode sulla cartella corrente
```

Al primo avvio, dentro OpenCode, usa `/connect` per accedere a un provider. Le
credenziali vengono salvate in `.opencode-box/data` della cartella del progetto,
quindi restano disponibili per i container successivi lanciati da lì.

`oc init` crea anche il file `.env` nella root di questo repository, se non
esiste già. Quel file contiene le impostazioni usate da `oc` e da
`docker compose` (vedi [API key e variabili](#api-key-e-variabili)).

## Comandi

```bash
oc                            # TUI di OpenCode (monta $PWD in /workspace)
oc run "spiega questo repo"   # argomenti passati a opencode
oc shell                      # bash interattiva nel container
oc exec -- git status         # esegue un comando qualsiasi
oc exec -- npm test           # ...anche tool del progetto
oc paths                      # mostra workspace e cartelle locali usate
oc clean                      # rimuove lo stato locale (alias: oc delete)
oc clean --dry-run            # mostra cosa verrebbe rimosso
oc init                       # crea .env e cartelle locali, builda l'immagine
oc build                      # rebuild dopo aver modificato il Dockerfile
oc update                     # alias di build: aggiorna subito l'immagine
oc help                       # aiuto
```

Per lavorare su un'altra cartella senza cambiare directory:

```bash
oc --workspace ~/progetti/mio-progetto
# oppure
WORKSPACE=~/progetti/mio-progetto oc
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
| `--network NAME` | bridge predefinita di Docker | rete Docker a cui unirsi (es. `bridge`, `mynet`, `host`, `none`) |
| `-v, --mount SPEC` | – | bind mount extra (es. `~/dati:/dati:ro`), ripetibile |
| `--docker-arg ARG` | – | argomento extra per `docker run`, ripetibile |
| `--env-file FILE` | – | file di variabili aggiuntivo, ripetibile |
| `--docker-socket` | off | monta `/var/run/docker.sock` |
| `--no-docker-socket` | – | non montarlo (default) |
| `--ephemeral` | off | usa stato temporaneo, rimosso all'uscita del comando |
| `-h, --help` | – | mostra l'aiuto |
| `--` | – | tutto ciò che segue viene passato a opencode |

Esempi:

```bash
oc -c 2 -m 4g                     # TUI con 2 CPU e 4 GB di RAM
oc --cpus 0.5 --memory 1g shell   # limiti anche per la shell
oc --port 4096:4096               # pubblica la porta della Web UI
oc --network mynet                # si unisce a una rete bridge definita dall'utente
oc --mount ~/dataset:/dataset:ro  # dati extra in sola lettura
oc --workspace ~/altro-progetto   # lavora su un'altra cartella
oc --box-dir ~/.cache/oc-box      # stato fuori dal progetto
oc -- --server http://localhost:4096   # flag passati direttamente a opencode
```

Il parser si ferma al primo argomento che non è un'opzione di `oc`: da lì in
poi tutto viene passato a `opencode`. Quindi anche `oc --server ...`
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
| `~/.gitconfig`, `~/.ssh` | idem, **sola lettura** | se esistono (solo con `oc`) |
| `$SSH_AUTH_SOCK` | `/tmp/ssh-agent.sock` | inoltro dell'agent SSH (solo con `oc`) |

Ogni progetto ha quindi il suo OpenCode isolato: l'installazione dell'host non
viene toccata. `.opencode-box/` viene creata al primo avvio con dentro un
`.gitignore` (`*`), così non sporca il repository.

Se preferisci tenere lo stato altrove (per esempio perché il database può
crescere fino a centinaia di MB):

```bash
oc --box-dir ~/.local/state/opencode-box
# oppure
OC_BOX_DIR=~/.local/state/opencode-box oc
```

Per condividere il login tra più progetti, copia `.opencode-box/data` da un
progetto all'altro.

Per rimuovere lo stato locale del progetto:

```bash
oc clean              # chiede conferma
oc clean --dry-run    # mostra cosa verrebbe rimosso
oc clean --yes        # non chiede conferma
oc clean --env        # rimuove anche il file .env del repository
```

`oc delete` è un alias di `oc clean`. Di default rimuove solo `$BOX_DIR`;
`--env` rimuove anche il file `.env` del repository. Non tocca il workspace, il
repository né l'immagine Docker.

Per una singola sessione senza lasciare stato locale:

```bash
oc --ephemeral
oc --ephemeral shell
```

`--ephemeral` usa una cartella temporanea al posto di `.opencode-box` e la
rimuove all'uscita del comando. Login, sessioni e tool installati durante la
sessione non vengono conservati. Il file `.env` viene comunque letto, quindi le
API key restano disponibili. Non è combinabile con `--box-dir`/`OC_BOX_DIR`.

## API key e variabili

Le API key dei provider vanno nel file `.env` nella root di questo repository.
Se il file non esiste ancora, puoi partire dal modello:

```bash
cp .env.example .env
```

Se invece `oc init` lo ha già creato, aggiungi le chiavi a quel file. Per
esempio:

```bash
ANTHROPIC_API_KEY=sk-ant-...
OPENAI_API_KEY=sk-...
OPENROUTER_API_KEY=sk-or-...
```

`oc` passa automaticamente quel file al container, quindi le chiavi sono
disponibili sia nella TUI sia in `oc shell`. Anche `docker compose` lo legge.

Variabili d'ambiente supportate da `oc` (equivalenti alle opzioni):

| Variabile | Opzione | Default | Significato |
| --- | --- | --- | --- |
| `OC_IMAGE` | `--image` | `opencode-devbox:latest` | nome/tag dell'immagine |
| `OC_CPUS` | `-c, --cpus` | nessuno | limite di CPU |
| `OC_MEMORY` | `-m, --memory` | nessuno | limite di memoria |
| `OC_DOCKER_ARGS` | `--docker-arg` | – | argomenti extra per `docker run` |
| `OC_DOCKER_SOCKET` | `--docker-socket` | `0` | monta `/var/run/docker.sock` |
| `OC_NETWORK` | `--network` | bridge predefinita di Docker | rete Docker a cui unirsi |
| `WORKSPACE` | `--workspace` | `$PWD` | cartella host montata in `/workspace` |
| `OC_BOX_DIR` | `--box-dir` | `$WORKSPACE/.opencode-box` | cartella locale di config/cache/tool |

## Limiti di risorse (CPU e memoria)

Di default il container può usare tutte le risorse dell'host. Per limitarlo, usa
`--cpus` e `--memory` (oppure le variabili `OC_CPUS` / `OC_MEMORY`):

```bash
oc --cpus 2 --memory 4g               # TUI con 2 CPU e 4 GB di RAM
oc -c 1 -m 1g exec -- npm test        # vale per qualsiasi sottocomando
OC_CPUS=2 OC_MEMORY=4g oc             # stesso effetto via ambiente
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

## Rete

Di default il container usa la rete bridge predefinita di Docker. Per unirsi a
una rete bridge definita dall'utente:

```bash
docker network create mynet
oc --network mynet
```

Lo stesso tramite variabile d'ambiente:

```bash
OC_NETWORK=mynet oc
```

`--network` accetta gli stessi valori di `docker run --network`: `bridge`,
`host`, `none`, il nome di una rete oppure `container:<nome|id>`. La rete
definita dall'utente deve esistere già; `oc` non la crea. Le reti bridge create
dall'utente offrono DNS automatico tra container, mentre quella predefinita di
Docker no.

Con `--network host` le porte pubblicate con `-p` vengono ignorate. Con
`--network none` il container non ha accesso alla rete.

Per le altre opzioni di `docker run` resta disponibile `--docker-arg`.

## Installare tool nel container

OpenCode può installare ciò che gli serve direttamente nel container: basta
chiederglielo nel prompt (per esempio «installa ripgrep e jq e usa jq per
filtrare questo JSON»), oppure farlo a mano da `oc shell`:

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
*base essenziale*) e ricostruisci con `oc build`.

## Alternativa con docker compose

```bash
cp .env.example .env       # imposta WORKSPACE, USER_ID e GROUP_ID corretti
oc init                # crea le cartelle locali (.opencode-box)
docker compose build
docker compose run --rm devbox            # avvia opencode
docker compose run --rm devbox bash       # shell
docker compose run --rm devbox git status # comando
```

Compose usa `WORKSPACE` dal `.env` come cartella montata in `/workspace` e come
base per `.opencode-box/`; `OC_CPUS` e `OC_MEMORY` nel `.env` applicano i limiti
di risorse. Imposta `WORKSPACE` al percorso del progetto su cui vuoi lavorare
(`.` se il progetto è questo repository). A differenza di `oc`, la
configurazione compose non monta `~/.gitconfig`, `~/.ssh` né l'agent SSH: se
servono, aggiungi i volumi in `compose.yaml`.

## Docker dentro il container (facoltativo)

Per usare `docker`/`docker compose` dal container serve il socket dell'host:

```bash
oc --docker-socket shell     # equivalente a OC_DOCKER_SOCKET=1 oc shell
```

Il socket dà al container i privilegi di root sull'host: usalo solo se ti serve
davvero. La CLI `docker` non è inclusa nell'immagine; installala nella sessione
con `sudo apt-get install -y docker.io` (o aggiungila al `Dockerfile` se ti
serve sempre) e ricostruisci con `oc build`.

## Personalizzare e aggiornare l'immagine

Aggiungi i pacchetti che ti servono nel `Dockerfile` (sezione *base essenziale*),
poi ricostruisci:

```bash
oc build --no-cache
```

La base è l'ultima `debian:stable-slim` e OpenCode è il binario standalone
scaricato dall'endpoint `latest`. La build esegue anche `apt-get update` e
`apt-get upgrade`, quindi applica gli aggiornamenti disponibili della base
Debian. Con `oc`, ogni build usa `--pull` e un `CACHE_BUST` che invalida il
layer di OpenCode, così prende le versioni disponibili in quel momento.

L'immagine non viene mai aggiornata automaticamente: `oc` la costruisce solo
se non esiste. Su un terminale interattivo chiede conferma prima; in script e
contesti non interattivi la costruisce senza chiedere. Per applicare gli
aggiornamenti di OpenCode e Debian:

```bash
oc update          # alias di build
oc build --no-cache
```

OpenCode può notificare quando è disponibile una nuova versione. Gli
aggiornamenti fatti dentro il container sono temporanei, perché il filesystem
del container viene scartato all'uscita: usa sempre `oc update` per mantenere
la nuova versione nell'immagine.

Anche le modifiche al `Dockerfile` e ai pacchetti di sistema richiedono
`oc build` (o `oc update`).

Con `docker compose` l'aggiornamento va forzato a mano:

```bash
docker compose build --pull --no-cache
```

`stable-slim` segue la stable corrente di Debian, quindi un rebuild può passare
a una nuova release del sistema operativo. Per una base riproducibile, sostituisci
il `FROM` con la codename esplicita, ad esempio `debian:trixie-slim`.

Il comando `oc help` elenca tutte le opzioni disponibili (`--cpus`,
`--memory`, `--port`, `--network`, `--mount`, `--workspace`, `--box-dir`,
`--docker-arg`, `--env-file`, `--docker-socket`, `--ephemeral`, …), i comandi
`clean`/`delete` e le relative opzioni `--yes`/`--dry-run`/`--env`.

## Struttura del repository

```text
.
├── bin/              # contiene il wrapper oc: build, avvio, shell, exec, path
├── Dockerfile        # immagine Debian slim + OpenCode standalone
├── compose.yaml      # alternativa con Docker Compose
├── .env.example      # modello per UID/GID, workspace e API key
├── README.md         # documentazione in inglese (default)
└── README.it.md      # documentazione in italiano
```

## Note e risoluzione problemi

- **Docker non risponde** → avvia Docker Desktop (o il daemon): `oc` controlla e te lo segnala.
- **File di proprietà sbagliata (Linux)** → ricostruisci con gli UID corretti. Con `oc`, `oc build` usa automaticamente `id -u`/`id -g` dell'host; con compose imposta `USER_ID` e `GROUP_ID` nel `.env`.
- **Un tool «sparisce» dopo il riavvio** → era un pacchetto apt: installalo nel `Dockerfile` o reinstalla nella sessione. Quelli in `~/.local` (npm/pipx) restano.
- **Il container consuma troppa RAM/CPU** → usa `oc --cpus 2 --memory 4g` (o `OC_CPUS`/`OC_MEMORY`, vedi [Limiti di risorse](#limiti-di-risorse-cpu-e-memoria)).
- **Caratteri/colori strani nella TUI** → imposta `TERM=xterm-256color` (già fatto) e usa un terminale con supporto 256 colori.
- **Web UI / server non raggiungibile** → la rete è isolata nel container; pubblica la porta, es. `oc --port 4096:4096`.
- **Stato locale troppo grande / da condividere** → usa `--box-dir /percorso/condiviso` (o `OC_BOX_DIR=...`); il database in `.opencode-box/data` può arrivare a centinaia di MB.
- **L'immagine non si aggiorna da sola** → è previsto: esegui `oc update` per ricostruirla con l'ultima versione di OpenCode e gli aggiornamenti Debian.
- **Vuoi ripartire da zero** → esegui `oc clean` (o `oc delete`) per rimuovere lo stato locale del progetto. Perdi login, sessioni e tool installati per quel progetto.
- **Vuoi una sessione usa e getta** → usa `oc --ephemeral`; lo stato viene eliminato all'uscita del comando.
