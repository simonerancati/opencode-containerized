# OpenCode Dev Box

[English](README.md) | **Italiano**

Un modo semplice per eseguire [OpenCode](https://opencode.ai) in un container
Docker, lavorando direttamente sui file del progetto che si trova sull'host.

L'immagine parte da Debian slim per impostazione predefinita e contiene OpenCode
e pochi strumenti di base (`ca-certificates`, `curl`, `git`, `openssh-client`,
`sudo`, `tar`). Puoi scegliere un'immagine base Linux diversa per ogni progetto;
la build installa gli stessi strumenti quando la base fornisce `apt`, `apk`,
`dnf` o `yum`. Tutto il resto si installa dentro il container quando serve,
senza toccare l'installazione dell'host.

Repository: <https://github.com/simonerancati/opencode-containerized>

## Caratteristiche

- **OpenCode pronto all'uso**: il binario standalone viene scaricato durante la
  build, senza dover installare nulla sull'host.
- **Stato isolato per progetto**: configurazione, login, sessioni, cache e tool
  installati a runtime restano in `.opencode-box/` dentro il progetto.
- **Immagine base personalizzata per progetto**: scegli l'immagine con
  `oc build --base IMAGE`; la scelta viene salvata in `.opencode-box/box.conf`
  e mantenuta dagli aggiornamenti successivi.
- **File con i tuoi permessi**: l'utente interno al container usa lo stesso
  UID/GID dell'host.
- **Limiti di risorse opzionali**: CPU, memoria, porte e mount aggiuntivi
  configurabili da riga di comando.
- **Aggiornamento esplicito**: `oc update` ricostruisce l'immagine con
  l'ultima versione di OpenCode, l'immagine base salvata e i suoi aggiornamenti
  di sistema. Nulla viene aggiornato automaticamente.
- **Due modi d'uso**: lo script `oc` oppure `docker compose`.
- **Reti aziendali**: le variabili proxy standard e i certificati CA privati
  vengono inoltrati al container.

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

oc init   # crea .env, .opencode-box e box.conf, builda l'immagine
oc        # avvia OpenCode sulla cartella corrente
```

Al primo avvio, dentro OpenCode, usa `/connect` per accedere a un provider. Le
credenziali vengono salvate in `.opencode-box/data` della cartella del progetto,
quindi restano disponibili per i container successivi lanciati da lì.

`oc init` crea anche il file `.env` nella root di questo repository, se non
esiste già. Quel file contiene le impostazioni usate da `oc` e da
`docker compose` (vedi [API key e variabili](#api-key-e-variabili)).
L'immagine base e il tag dell'immagine vengono salvati per progetto in
`.opencode-box/box.conf` (Debian per impostazione predefinita).

## Comandi

```bash
oc                            # TUI di OpenCode (monta $PWD in /workspace)
oc run "spiega questo repo"   # argomenti passati a opencode
oc shell                      # bash interattiva nel container
oc exec -- git status         # esegue un comando qualsiasi
oc exec -- npm test           # ...anche tool del progetto
oc paths                      # mostra percorsi e immagine in uso
oc clean                      # rimuove lo stato locale (alias: oc delete)
oc clean --dry-run            # mostra cosa verrebbe rimosso
oc clean --all                # rimuove anche le impostazioni dell'immagine
oc init                       # crea .env e cartelle locali, builda l'immagine
oc build                      # rebuild dopo aver modificato il Dockerfile
oc build --base node:22       # rebuild da un'altra base (salvata per il progetto)
oc update                     # alias di build: usa la base salvata e aggiorna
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
Ogni opzione che accetta un valore ha anche la forma `--nome=valore`. `build`,
`update` e `init` accettano `--base` e `--image` anche dopo il comando.

| Opzione | Default | Significato |
| --- | --- | --- |
| `-c, --cpus N` | nessuno | limite di CPU (es. `2`, `1.5`, `0.5`) |
| `-m, --memory SIZE` | nessuno | limite di memoria (es. `4g`, `512m`) |
| `--base IMAGE` | `debian:stable-slim` | immagine base, salvata per progetto |
| `--image NAME` | `opencode-devbox:latest` | nome/tag dell'immagine, salvato per progetto |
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
oc build --base node:22           # usa un'altra base per questo progetto
oc --base python:3.12             # cambia base, ricostruisce e avvia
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
| `$BOX_DIR/box.conf` | – | immagine base e tag (non montato) |
| `~/.gitconfig`, `~/.ssh` | idem, **sola lettura** | se esistono (solo con `oc`) |
| `$SSH_AUTH_SOCK` | `/tmp/ssh-agent.sock` | inoltro dell'agent SSH (solo con `oc`) |

Ogni progetto ha quindi il suo OpenCode isolato: l'installazione dell'host non
viene toccata. `.opencode-box/` viene creata al primo avvio con dentro un
`.gitignore` (`*`), così non sporca il repository.

`box.conf` registra le impostazioni dell'immagine per il progetto:

```ini
IMAGE=opencode-devbox:myproject-1234567890
BASE_IMAGE=node:22
```

`oc build --base IMAGE` (o `oc --base IMAGE`) lo aggiorna e ricostruisce
l'immagine. `oc update` mantiene la base salvata. Anche il tag dell'immagine è
specifico del progetto quando la base non è Debian, così progetti diversi non
si sovrascrivono a vicenda.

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
oc clean --all        # rimuove anche le impostazioni dell'immagine
```

`oc delete` è un alias di `oc clean`. Di default rimuove le sottocartelle dello
stato ma mantiene `box.conf`, così l'immagine base non viene dimenticata.
`--all` rimuove anche `box.conf`, mentre `--env` rimuove anche il file `.env`
del repository. Non tocca il workspace, il repository né l'immagine Docker.

Per una singola sessione senza lasciare stato locale:

```bash
oc --ephemeral
oc --ephemeral shell
```

`--ephemeral` usa una cartella temporanea al posto di `.opencode-box` e la
rimuove all'uscita del comando. Login, sessioni e tool installati durante la
sessione non vengono conservati. Il file `.env` viene comunque letto, quindi le
API key restano disponibili. Legge `box.conf` ma non lo scrive, e non è
combinabile con `--box-dir`/`OC_BOX_DIR` né con `--base`/`OC_BASE_IMAGE`.

## Immagine base personalizzata

Per impostazione predefinita l'immagine viene costruita da `debian:stable-slim`.
Per usare una base diversa per un progetto:

```bash
oc build --base node:22
# oppure, per ricostruire e avviare subito
oc --base python:3.12
```

La scelta viene salvata in `.opencode-box/box.conf` ed è usata dalle build
successive: `oc update` aggiorna OpenCode e i pacchetti della base senza
cambiare l'immagine base. Per cambiarla di nuovo, esegui
`oc build --base IMAGE`.

È utile quando il progetto richiede strumenti già presenti in un'immagine (per
esempio `node:22`, `python:3.12`, `golang:1.22` o un'immagine interna). Lo stato
di OpenCode in `.opencode-box` (login, sessioni, dati) viene mantenuto; viene
ricostruita solo l'immagine. I tool installati in `.opencode-box/local` restano
disponibili, mentre i pacchetti installati con `apt` dentro il container non
fanno parte della nuova immagine.

Il tag dell'immagine è specifico del progetto quando la base non è Debian
(`opencode-devbox:<progetto>-<hash>`), così progetti con basi diverse non si
sovrascrivono. `--image NAME` sceglie un tag esplicito e viene salvato;
`OC_IMAGE` è un override valido solo per il comando corrente.

Qualsiasi immagine Linux con una shell POSIX e una libc compatibile con il
binario di OpenCode può essere usata. La build installa `git`, `curl`, `tar`,
`bash` e `sudo` quando trova `apt`, `apk`, `dnf` o `yum`; con altre immagini
presuppone che la base li fornisca già. Le immagini senza shell (per esempio
`distroless` o `scratch`) non sono supportate. Le immagini basate su Alpine
sono accettate solo se il binario di OpenCode funziona con la loro libc.

`oc` usa `--pull` a ogni build, quindi un tag modificabile come `node:22` può
cambiare. Per una base fissa, usa un tag di versione o un digest:

```bash
oc build --base node:22@sha256:...
```

`oc paths` mostra l'immagine salvata, la base e il percorso di `box.conf`. Per
azzerare lo stato ma mantenere la base, usa `oc clean`; `oc clean --all` rimuove
anche le impostazioni dell'immagine.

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
| `OC_BASE_IMAGE` | `--base` | `debian:stable-slim` | override della base valido solo per il comando corrente (non salvato) |
| `OC_IMAGE` | `--image` | `opencode-devbox:latest` | override di nome/tag valido solo per il comando corrente (non salvato) |
| `OC_CPUS` | `-c, --cpus` | nessuno | limite di CPU |
| `OC_MEMORY` | `-m, --memory` | nessuno | limite di memoria |
| `OC_DOCKER_ARGS` | `--docker-arg` | – | argomenti extra per `docker run` |
| `OC_DOCKER_SOCKET` | `--docker-socket` | `0` | monta `/var/run/docker.sock` |
| `OC_NETWORK` | `--network` | bridge predefinita di Docker | rete Docker a cui unirsi |
| `WORKSPACE` | `--workspace` | `$PWD` | cartella host montata in `/workspace` |
| `OC_BOX_DIR` | `--box-dir` | `$WORKSPACE/.opencode-box` | cartella locale di config/cache/tool |

Le opzioni `--base` e `--image` salvano la scelta in `.opencode-box/box.conf`;
le variabili d'ambiente corrispondenti valgono solo per il comando corrente.

`oc` inoltra anche `HTTP_PROXY`, `HTTPS_PROXY`, `ALL_PROXY`, `NO_PROXY` (e le
varianti minuscole) e `NODE_EXTRA_CA_CERTS`; vedi
[Proxy e certificati](#proxy-e-certificati).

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

### Proxy e certificati

`oc` inoltra le variabili proxy standard dell'ambiente host: `HTTP_PROXY`,
`HTTPS_PROXY`, `ALL_PROXY`, le varianti minuscole e `NO_PROXY`. Quando un proxy
è configurato, aggiunge sempre `localhost`, `127.0.0.1` e `::1` a `NO_PROXY`,
perché OpenCode usa connessioni loopback tra la CLI e il servizio in background.

Se `NODE_EXTRA_CA_CERTS` punta a un file PEM sull'host, `oc` lo monta in sola
lettura nel container e imposta la variabile al percorso interno. Così OpenCode
può fidarsi di un proxy aziendale o di un certificato di ispezione.

Le stesse variabili si possono mettere nel `.env` per mantenerle a ogni
esecuzione. In quel caso, includi tu gli indirizzi loopback in `NO_PROXY`:

```bash
HTTP_PROXY=http://proxy.example.com:8080
HTTPS_PROXY=http://proxy.example.com:8080
NO_PROXY=localhost,127.0.0.1,::1
```

Con il `.env`, `NODE_EXTRA_CA_CERTS` deve essere un percorso interno al
container; monta il file PEM con `--mount`/`-v` (oppure aggiungi il volume in
`compose.yaml`). Le variabili dell'ambiente host hanno la precedenza sulla
stessa variabile nel `.env`.

Per le build dietro proxy, `oc` passa le variabili proxy come argomenti di
build a Docker. `docker compose` usa la configurazione proxy del client Docker
o `build.args` espliciti, e passa al container le variabili presenti nel `.env`.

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
*base essenziale*) e ricostruisci con `oc build`, oppure scegli un'immagine base
che contiene già gli strumenti che ti servono:

```bash
oc build --base node:22
```

## Alternativa con docker compose

```bash
cp .env.example .env       # imposta WORKSPACE, USER_ID e GROUP_ID corretti
oc init                    # crea le cartelle locali (.opencode-box)
docker compose build
docker compose run --rm devbox            # avvia opencode
docker compose run --rm devbox bash       # shell
docker compose run --rm devbox git status # comando
```

Compose usa `WORKSPACE` dal `.env` come cartella montata in `/workspace` e come
base per `.opencode-box/`; `OC_CPUS` e `OC_MEMORY` nel `.env` applicano i limiti
di risorse. `OC_BASE_IMAGE` nel `.env` sceglie l'immagine base per
`docker compose build`, e `OC_IMAGE` sceglie il tag dell'immagine. A differenza
di `oc`, compose non legge `.opencode-box/box.conf`, quindi usa file `.env`
separati se ti servono basi diverse per progetti diversi. Imposta `WORKSPACE` al
percorso del progetto su cui vuoi lavorare (`.` se il progetto è questo
repository). A differenza di `oc`, la configurazione compose non monta
`~/.gitconfig`, `~/.ssh` né l'agent SSH: se servono, aggiungi i volumi in
`compose.yaml`.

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

L'immagine base e il tag dell'immagine sono impostazioni del progetto, non fisse
nel Dockerfile. Usa `--base` per cambiarle:

```bash
oc build --base node:22
oc update
```

`oc update` ricostruisce l'immagine con l'ultima versione di OpenCode e gli
aggiornamenti di sistema disponibili nella base salvata; non cambia la base. Con
`oc`, ogni build usa `--pull` e un `CACHE_BUST` che invalida il layer di
OpenCode.

Per aggiungere pacchetti all'immagine stessa, modifica il `Dockerfile` (sezione
*base essenziale*) e ricostruisci:

```bash
oc build --no-cache
```

La base predefinita è `debian:stable-slim`, che segue la release stable corrente
di Debian. Per una base riproducibile, usa un tag esplicito o un digest:

```bash
oc build --base debian:trixie-slim
oc build --base debian:trixie-slim@sha256:...
```

L'immagine non viene mai aggiornata automaticamente: `oc` la costruisce solo se
non esiste. Su un terminale interattivo chiede conferma prima; in script e
contesti non interattivi la costruisce senza chiedere. Per applicare gli
aggiornamenti di OpenCode e della base:

```bash
oc update
oc build --no-cache
```

OpenCode può notificare quando è disponibile una nuova versione. Gli
aggiornamenti fatti dentro il container sono temporanei, perché il filesystem
del container viene scartato all'uscita: usa sempre `oc update` per mantenere
la nuova versione nell'immagine.

Con `docker compose`, imposta `OC_BASE_IMAGE` e `OC_IMAGE` nel `.env` e forza
gli aggiornamenti a mano:

```bash
docker compose build --pull --no-cache
```

Il comando `oc help` elenca tutte le opzioni disponibili (`--base`, `--image`,
`--cpus`, `--memory`, `--port`, `--network`, `--mount`, `--workspace`,
`--box-dir`, `--docker-arg`, `--env-file`, `--docker-socket`, `--ephemeral`,
…), i comandi `clean`/`delete` e le relative opzioni
`--yes`/`--dry-run`/`--env`/`--all`.

## Struttura del repository

```text
.
├── bin/              # contiene il wrapper oc: build, avvio, shell, exec, path
├── Dockerfile        # OpenCode su una base Linux configurabile
├── compose.yaml      # alternativa con Docker Compose
├── .env.example      # modello per UID/GID, workspace, base e API key
├── README.md         # documentazione in inglese (default)
└── README.it.md      # documentazione in italiano
```

## Note e risoluzione problemi

- **Docker non risponde** → avvia Docker Desktop (o il daemon): `oc` controlla e te lo segnala.
- **File di proprietà sbagliata (Linux)** → ricostruisci con gli UID corretti. Con `oc`, `oc build` usa automaticamente `id -u`/`id -g` dell'host; con compose imposta `USER_ID` e `GROUP_ID` nel `.env`.
- **Un tool «sparisce» dopo il riavvio** → era un pacchetto apt: installalo nel `Dockerfile`, scegli una base che lo fornisce (`oc build --base IMAGE`) o reinstallalo nella sessione. Quelli in `~/.local` (npm/pipx) restano.
- **Servono tool già presenti in un'altra immagine** → esegui `oc build --base IMAGE`; la scelta viene salvata per progetto e `oc update` la mantiene. Lo stato del progetto in `.opencode-box` non viene rimosso.
- **La base salvata non viene usata** → controlla `oc paths`; se l'immagine è stata costruita da un'altra base, esegui `oc build --base IMAGE`.
- **Il container consuma troppa RAM/CPU** → usa `oc --cpus 2 --memory 4g` (o `OC_CPUS`/`OC_MEMORY`, vedi [Limiti di risorse](#limiti-di-risorse-cpu-e-memoria)).
- **Caratteri/colori strani nella TUI** → imposta `TERM=xterm-256color` (già fatto) e usa un terminale con supporto 256 colori.
- **Web UI / server non raggiungibile** → la rete è isolata nel container; pubblica la porta, es. `oc --port 4096:4096`.
- **Stato locale troppo grande / da condividere** → usa `--box-dir /percorso/condiviso` (o `OC_BOX_DIR=...`); il database in `.opencode-box/data` può arrivare a centinaia di MB.
- **L'immagine non si aggiorna da sola** → è previsto: esegui `oc update` per ricostruirla con l'ultima versione di OpenCode e gli aggiornamenti della base salvata.
- **Vuoi ripartire da zero** → esegui `oc clean` (o `oc delete`) per rimuovere lo stato locale del progetto mantenendo l'immagine base. Aggiungi `--all` per rimuovere anche le impostazioni dell'immagine. Perdi login, sessioni e tool installati per quel progetto.
- **Vuoi una sessione usa e getta** → usa `oc --ephemeral`; lo stato viene eliminato all'uscita del comando.
