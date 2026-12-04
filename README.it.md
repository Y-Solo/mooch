<p align="center"><img src="docs/assets/logo.svg" alt="MOOCH — Model On Otherwise-Chill Hardware" width="460"></p>

> 🌐 [English](README.md) · [Français](README.fr.md) · [Español](README.es.md) · [Deutsch](README.de.md) · [Português (BR)](README.pt-BR.md) · **Italiano** · [Nederlands](README.nl.md) · [Polski](README.pl.md)

# MOOCH

> Il tuo PC da gaming, che di nascosto fa il server IA locale.

<p align="center"><img src="docs/assets/hero.svg" alt="An always-on mini-PC wakes a sleeping gaming PC on demand" width="100%"></p>

---

## Perché esiste

Un PC da gaming è un piccolo miracolo di ingegneria. Passa anche gran parte della sua vita al 3 % di
carico, aspettando che tu abbia finalmente tempo libero.

Nel frattempo ti vengono offerte due risposte costose: comprare un «PC per l'IA» — una seconda
macchina che fa *solo* inferenza — oppure affittare, in abbonamento, una fetta del data center di
qualcun altro che conta ogni token che digiti. Due bollette in più, per una capacità che ti serve
solo ogni tanto.

È il modo sbagliato di ragionare. La macchina costosa è già lì, sotto la tua scrivania, spenta.

La parte costosa ce l'hai già. Una GPU moderna è esattamente l'hardware che vuole un piccolo modello
linguistico. Quindi, invece di comprare un'altra scatola, **lascia che quella che hai lavori mentre
tu non la usi**:

- Nessuno alla tastiera? Serve un'IA locale sulla tua rete.
- Ti siedi a giocare? Si fa da parte all'istante — la GPU è tua, senza discutere.
- Per un po' nessuno ne ha bisogno? Torna a dormire, e il tuo contatore elettrico smette di
  accorgersi che esiste.

È la stessa idea di affittare una stanza libera mentre sei al lavoro — solo che l'inquilino è un
modello linguistico, non lascia mai briciole sul piano di lavoro e ti paga in abbonamenti risparmiati.

## Cosa fa

- Esegue un LLM locale sul tuo hardware — tramite [Strata](https://github.com/Niko1221/Strata),
  [PolyStrata](https://github.com/simplexai-labs/PolyStrata) o
  [llama.cpp](https://github.com/ggml-org/llama.cpp), a tua scelta — e parla l'**API di OpenAI**: la
  usa l'**Hermes Agent** della tua macchina sempre accesa, e anche qualsiasi altro client dove puoi
  impostare un URL di base.
- Sveglia il PC su richiesta con un pacchetto Wake-on-LAN — per il resto del tempo resta **spento**.
- **Si fa da parte nell'istante in cui un umano effettua l'accesso.** Giocare e servire un'IA non
  condividono una GPU con eleganza; questa conosce il suo posto.
- **Si spegne da solo quando è inattivo.** Se è stato svegliato per una richiesta e nessuno ha
  effettuato l'accesso, si spegne di nuovo dopo un po' — nessun demone che ti scalda lo studio alle
  2 di notte.
- **Nulla esce da casa tua.** Niente cloud, niente account, niente chiave API, nessuno che conta i
  tuoi token.
- L'installazione richiede `root` una volta. L'uso — scegliere modelli, controllare lo stato,
  disinstallare — non richiede `root` per niente.

## Una giornata tipo

```
08:12  Accendi il PC e fai l'accesso per leggere le notizie.  -> l'IA resta spenta, la GPU e tua
09:00  Esci per andare al lavoro.                             -> lo spegni tu; si spegne da solo solo se
                                                                nessuno ha fatto l'accesso
14:30  Il tuo mini-PC sempre acceso ha bisogno di risposta.   -> sveglia il PC, che carica il modello,
                                                                risponde e torna a dormire
21:04  Torni a casa e fai l'accesso per giocare.              -> l'IA si ferma di colpo; la GPU e tua
22:40  Esci e vai a letto.                                    -> l'IA torna silenziosamente, senza riavvio
```

## Il quadro generale: ridurre il consumo di base

Il numero interessante in una casa non è il picco. È la *base* — i watt che paghi ogni ora di ogni
giorno, che ci sia qualcuno in casa o no.

Le case moderne si riempiono silenziosamente di macchine sempre accese: un NAS, un host homelab, un
server domotico. Sempre più spesso è un piccolo Proxmox che già tieni acceso — e molti girano su un
**Intel N100 o simile**, in idle intorno ai dieci watt. Una luce notturna con delle opinioni.

Metti un agente su quella scatola e diventa silenziosamente utile: un solo comando avvia un **Hermes
Agent** in LXC (helper mantenuto dalla community, qui sotto), e ora hai un assistente sempre
presente, al prezzo di una lampadina.

Quella scatolina non può eseguire un modello serio, e non dovrebbe provarci. È qui che MOOCH fa la
sua parte: l'agente chiede il suo modello locale, non ottiene risposta, e un piccolo pezzo di MOOCH
sulla macchina sempre accesa sveglia il PC da gaming con un pacchetto magico. La richiesta passa, la
risposta torna indietro, e la macchina grande torna subito a dormire.

Due macchine, ognuna fa ciò che sa fare bene:

- la piccola non dorme mai e consuma pochissimo;
- la grande si sveglia solo per lavorare.

Il risultato è una casa il cui livello minimo di consumo resta dove l'hai fissato — e una GPU da 400
watt che funziona quando se lo merita, non perché lasciarla accesa era la strada più comoda.

```bash
# Sul tuo host Proxmox:
bash -c "$(curl -fsSL https://raw.githubusercontent.com/community-scripts/ProxmoxVE/main/ct/hermesagent.sh)"
```

È l'helper della community di [community-scripts.org](https://community-scripts.org/scripts/hermesagent):
un solo comando, e avvia un piccolo LXC **Debian 13** non privilegiato su Proxmox VE con Hermes Agent
dentro. Appartiene a quel progetto, non a MOOCH, e il comando segue il suo ramo `main` — vedi la sua
pagina per la versione e le risorse che otterrai davvero.

Poi punta il modello locale di quell'agente su MOOCH (vedi la guida *Local Models* di Hermes Agent).

- Documentazione Hermes Agent: <https://hermes-agent.nousresearch.com/docs>
- Script Proxmox: <https://community-scripts.org/scripts/hermesagent>

## E la parte che nessuno dovrebbe saltare: la privacy

Un modello locale non è solo una questione di watt.

Un agente come Hermes custodisce i tuoi file, la tua memoria, il tuo calendario, i tuoi accessi, la
tua casa. Sa moltissimo di te, e gli è affidato moltissimo accesso. Mandare ognuno di quei pensieri
a un data center di proprietà di una delle più grandi aziende del mondo è, diciamo, uno scambio
*interessante*.

Eseguire il modello a casa tiene il pensiero a casa. La memoria dell'agente resta sul tuo disco, le
domande non lasciano mai la tua rete locale e non c'è nessun contatore che gira in background. Il tuo
PC da gaming magari lavora in nero — ma lavora *per te*.

## Avvio rapido

Serve una macchina Linux con un podman recente e una GPU compatibile. È stato testato solo su
**Fedora Atomic «Bluefin»** — vedi *Requisiti* per la versione onesta di quell'affermazione. Su una
macchina nuova:

```bash
d=$(mktemp -d) && curl -fsSL https://github.com/Y-Solo/mooch/releases/latest/download/mooch.tar.gz | tar xz -C "$d" && sudo "$d/mooch/install.sh"
```

Scarica l'ultima **release**: un'istantanea sigillata, non un ramo, quindi quello che ottieni non può cambiare sotto di te. Puoi verificarlo prima di eseguirlo: vedi *Catena di fornitura* in [SECURITY.md](SECURITY.md).

Oppure prendi la strada lunga: leggi il codice, poi eseguilo dal checkout:

```bash
git clone https://github.com/Y-Solo/mooch
cd mooch
less install.sh
sudo ./install.sh
```

Se dopo qualcosa non va, `sudo ./diag.sh` (nel checkout) percorre tutta l'installazione e dice, in parole chiare, cosa ha trovato.

L'installer spiega ogni passo mentre procede, controlla il tuo hardware e — alla fine — stampa un
piccolo **prompt che puoi incollare nell'Hermes Agent che ospiti sul tuo mini-PC sempre acceso**,
così impara da solo a parlare con questa macchina. Nessun file di configurazione da scrivere a mano.

> **L'unico vero compromesso.** Quell'ultimo passo lo compie *l'agente stesso*, quindi l'agente deve
> essere attivo e «pensante» — il che significa che in quel momento gli serve ancora un modello cloud,
> perché non ce n'è ancora uno locale. È il piccolo compromesso del sistema: un modello cloud una
> volta, per presentare quello locale. È stato testato con **DeepSeek Flash**; ChatGPT, Gemini o
> Claude dovrebbero funzionare altrettanto bene. Una volta che MOOCH è in funzione, passi l'agente su
> di esso e resta sul tuo hardware.

Poi aggiungi un modello alla tua libreria, **sul PC da gaming** — uno qualsiasi, senza root e senza niente da modificare:

```bash
mooch pull inkling-2-mini/SQ-10        # eseguilo SUL PC da gaming
```

Tutto il rito è qui.

## Come funziona (versione breve)

```
   il tuo mini-PC (Hermes Agent)  ──pacchetto magico──▶  il PC da gaming si sveglia
                                 ──HTTP──────────────▶  un'IA locale risponde
                                 ──silenzio──────────▶  …e torna a dormire
```

<p align="center"><img src="docs/assets/flow.svg" alt="On-demand cycle: asleep, waking, serving, back to sleep" width="100%"></p>

<p align="center"><img src="docs/assets/architecture.svg" alt="Architecture: two rootless containers sharing a control directory" width="100%"></p>

Due piccoli container girano sotto un account dedicato, senza privilegi. L'IA vive in una scatola
senza accesso alla tua home né al tuo sistema; un piccolo controller sorveglia il tuo accesso e
spegne l'IA nel momento in cui entri. Il taglio passa da un semplice file, non da un socket — la
superficie più piccola possibile.

**Come parlarci.** L'API è quella di OpenAI — `POST /v1/chat/completions`, `POST /v1/responses`,
`GET /v1/models`, streaming incluso — più `POST /v1/messages` di Anthropic. Funzionerà qualsiasi
client dove puoi impostare un URL di base; il nome del modello lo scegli tu, e la chiave è quella che
hai configurato (o qualsiasi cosa, se non ne hai impostata nessuna). *Non* è un sostituto completo di
OpenAI: niente embeddings, niente generazione di immagini, niente audio. E l'indirizzo del client
deve essere nell'allowlist, come tutto il resto.

Se vuoi i dettagli, sono tutti in questo repository: il modello di sicurezza
([SECURITY.md](SECURITY.md)), le note di compatibilità ([docs/COMPAT.md](docs/COMPAT.md)), il
ragionamento di progettazione ([PUBLISHING.md](PUBLISHING.md)) e l'installer stesso, che spiega ogni
passo.

## Aggiungere modelli

Prendi quello che il tuo hardware e la tua curiosità riescono a portare:

```bash
mooch pull qwen/IQ3_XXS        # scaricare e passare
mooch pull inkling-2-mini/SQ-15
mooch current                  # cosa è caricato
mooch ls                       # cosa c'è su disco, con le dimensioni
mooch rm inkling-2-mini-SQ-15  # cancellare (chiede conferma)
```

Eseguili sul PC da gaming: è la macchina che custodisce i modelli. Si scaricano al primo avvio e il passaggio ha effetto senza riavvio. Anche elencare e cancellare non richiedono `root`.

## Motori

Il modello gira in un container, e a MOOCH non importa quale motore ci sia dentro. Ne forniamo tre:

| Motore | Cos'è | Immagine |
|---|---|---|
| **strata** | i pacchetti di Strata — il percorso collaudato | precompilata, bloccata |
| **polystrata** | il fork di Strata con il suo motore (GGUF, più modelli) | costruita sulla tua macchina da una ref bloccata |
| **llamacpp** | il server di llama.cpp, qualsiasi GGUF da Hugging Face | precompilata, bloccata per digest |

Un motore è un **file**: `engines/<nome>.conf`. Dice da dove viene l'immagine e come avviarlo —
niente dei motori è codificato in MOOCH: aggiungerne uno (Ollama, ad esempio) è lasciare un file.

Scegli quello che la sessione sempre accesa esegue al momento dell'installazione, e vedi o cambia la
preferenza in seguito:

```bash
sudo ./install.sh --engine polystrata     # default: strata
mooch engines                             # cosa è installato, e cos'è ciascuno
mooch set engine llamacpp                 # la preferenza (applicala con: mooch restart)
```

E confrontali **nella tua sessione**, sulla GPU, senza root — uno dopo l'altro, con qualsiasi
impostazione tu voglia:

```bash
mooch try --engine strata    inkling-2-mini/SQ-10
mooch try --engine llamacpp  ggml-org/Qwen3-0.6B-GGUF:Q8_0
mooch try --engine llamacpp --env LLAMA_ARG_CTX_SIZE=8192 --env LLAMA_ARG_N_GPU_LAYERS=99  <repo>:Q8_0
mooch try --stop
```

Ogni motore tiene i suoi modelli in **un unico volume condiviso** (`/var/lib/mooch/data`), così c'è un
solo `mooch ls` e un solo `mooch rm`. I motori che leggono il **GGUF** condividono anche una sola
cartella (`/var/lib/mooch/data/gguf`): un `.gguf` messo lì è visibile a tutti.

## Provare un modello nella tua sessione

`mooch try` esegue il **motore attivo** nella tua sessione (Strata per impostazione predefinita —
vedi la sezione Motori), sullo stesso archivio di modelli e con le stesse impostazioni — così puoi
mettere alla prova un modello, o metterlo a punto, mentre sei alla tastiera, e la sessione LLM
servirà poi esattamente ciò su cui ti sei fermato:

```bash
mooch try inkling-2-mini/SQ-10   # avvialo nella tua sessione (GPU); stampa l'endpoint e la chiave
mooch try --stop                 # fermalo
```

È un normale container rootless, eseguito come un piccolo **servizio utente systemd legato alla tua
sessione grafica**: l'endpoint è `http://127.0.0.1:8090/v1` (compatibile con OpenAI) ed è **fermato
automaticamente quando esci**, restituendo la GPU direttamente alla sessione LLM — che riprende da
sola, senza riavvio. Tiene la GPU finché è in esecuzione, quindi non avviarlo accanto alla sessione
LLM (che è comunque in pausa mentre hai effettuato l'accesso). La prima esecuzione scarica l'immagine
Strata nel tuo spazio (~1,3 GB) e scarica il modello se non è ancora nella libreria.

> **Un'ultima cosa, una volta sola.** `mooch try` raggiunge l'archivio condiviso tramite il gruppo
> `mooch`, e quel gruppo deve essere presente nella tua *sessione systemd* — cosa che avviene solo
> dopo un nuovo accesso completo. Quindi, una volta dopo l'installazione: esci e rientra (o riavvia).
> Un semplice `newgrp` non basta per il servizio. Se il gruppo manca, `mooch try` lo dice
> chiaramente invece di fallire in silenzio.

## Impostazioni (senza root, senza riavvio)

Due manopole contano ogni giorno, e vivono entrambe in un semplice file che puoi modificare senza
`sudo` — la modifica viene applicata entro pochi secondi:

```bash
mooch config                 # mostra le impostazioni attuali
mooch set idle 300           # spegni dopo 5 minuti di inattivita (default: 60)
mooch set idle 0             # non spegnere mai automaticamente
mooch set clients 192.168.1.20,127.0.0.1
mooch status                 # è in funzione, e cosa può chiedere l'agente remoto
mooch logs                   # seguire il log dell'LLM + del controller
```

L'installer chiede questo tempo durante l'installazione; cambialo poi in qualsiasi momento con
`mooch set idle <secondi>`.

## Requisiti

- Linux con **podman ≥ 4.4** (rootless) — l'installer ti dice, con parole chiare, cosa manca e
  esattamente come rimediare.
- Una GPU che il modello locale possa usare (l'installer sceglie per te la variante di motore giusta).

> **Avviso onesto.** Questo è stato costruito e testato su **Fedora Atomic «Bluefin»** — un sistema
> immutabile basato su bootc, con GNOME. È *progettato* per funzionare su altre distribuzioni
> (rolling, LTS, immutabili) perché tiene tutto in container e fuori da `/usr`, ma non è provato. Se
> lo provi altrove, una nota su com'è andata sarebbe davvero utile.

## Disinstallare

Niente qui è pensato per intrappolarti:

```bash
mooch uninstall
```

Tutto ciò che l'installer ha creato viene rimosso — l'account, le immagini, i modelli, la directory
condivisa e i due file di sistema. `KEEP_DATA=1 sudo ./uninstall.sh` conserva il modello
scaricato se pensi di tornare.

## La sicurezza in un respiro

Solo la tua rete locale può raggiungerlo, e solo dagli indirizzi che autorizzi. L'IA gira isolata:
niente bus di sistema, niente home, filesystem in sola lettura. Una regola polkit e un helper sono
tutti i privilegi coinvolti. I dettagli — e come verificare la firma di una release — sono in
[SECURITY.md](SECURITY.md).

## Contribuire

Idee, segnalazioni di bug e note del tipo «funziona sulla mia distro» sono benvenute — apri una issue
e saluta. Se sei qui perché anche tu ti sei sentito un po' in colpa guardando una buona GPU ferma,
sei tra amici.

## Licenza

MIT — vedi [LICENSE](LICENSE). Prendilo, eseguilo, cambialo, distribuiscilo. Solo non dare la colpa a
noi se la tua bolletta della luce sviluppa una personalità.
