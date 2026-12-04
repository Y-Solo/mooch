<p align="center"><img src="docs/assets/logo.svg" alt="MOOCH — Model On Otherwise-Chill Hardware" width="460"></p>

> 🌐 [English](README.md) · [Français](README.fr.md) · [Español](README.es.md) · [Deutsch](README.de.md) · [Português (BR)](README.pt-BR.md) · **Italiano** · [Nederlands](README.nl.md) · [Polski](README.pl.md)

# MOOCH

> Il tuo PC da gaming, che di nascosto fa il server IA locale.

<p align="center"><img src="docs/assets/hero.svg" alt="An always-on mini-PC wakes a sleeping gaming PC on demand" width="100%"></p>

---

## Perché esiste

Un PC da gaming è un piccolo miracolo di ingegneria. Passa anche gran parte della sua vita al 3 % di
carico, aspettando che tu abbia finalmente tempo libero.

Nel frattempo ti vendono un «PC per l'IA» — una seconda macchina costosa che fa *solo* inferenza — o
un abbonamento mensile che ti affitta una fetta del data center di qualcun altro e, in silenzio,
conta ogni token che digiti. Entrambi costano denaro. Il secondo costa anche elettricità due volte:
una per tenere accesa la tua macchina da gioco che non fa nulla, e una per tenere accesa la macchina
che hai comprato perché la prima non faceva nulla.

Era tutto al contrario.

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

- Esegue un LLM locale sul tuo hardware (tramite [Strata](https://github.com/Niko1221/Strata)),
  raggiungibile da qualsiasi client compatibile con OpenAI sulla tua rete locale.
- Sveglia il PC su richiesta con un pacchetto Wake-on-LAN — per il resto del tempo resta **spento**.
- **Si fa da parte nell'istante in cui un umano effettua l'accesso.** Giocare e servire un'IA non
  condividono una GPU con eleganza; questa conosce il suo posto.
- **Si spegne da solo quando è inattivo.** Nessun demone che ti scalda lo studio alle 2 di notte.
- **Nulla esce da casa tua.** Niente cloud, niente account, niente chiave API, nessuno che conta i
  tuoi token.
- L'installazione richiede `root` una volta. L'uso — scegliere modelli, controllare lo stato,
  disinstallare — non richiede `root` per niente.

## Una giornata tipo

```
08:12  Accendi il PC e fai l'accesso per leggere le notizie.  -> l'IA resta spenta, la GPU e tua
09:00  Esci per andare al lavoro.                             -> il PC si spegne da solo
14:30  L'altra tua macchina ha bisogno di una risposta.       -> manda un pacchetto magico; il PC si
                                                                sveglia, carica il modello, risponde
                                                                e torna a dormire
21:04  Torni a casa e fai l'accesso per giocare.              -> l'IA si fa da parte a meta frase
21:05  Il tuo gioco possiede l'intera GPU.                    -> come deve essere
23:40  Spegni per oggi.                                       -> tutto sta gia dormendo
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

Quella scatolina non può eseguire un modello serio, e non dovrebbe provarci. È qui che entra in gioco
MOOCH: il piccolo agente sempre acceso **sveglia il PC da gaming solo quando serve un modello
serio**, ottiene la risposta e la macchina grande torna subito a dormire.

Due macchine, ognuna fa ciò che sa fare bene:

- la piccola non dorme mai e consuma pochissimo;
- la grande si sveglia solo per lavorare.

Il risultato è una casa il cui livello minimo di consumo resta dove l'hai fissato — e una GPU da 400
watt che funziona quando se lo merita, non perché lasciarla accesa era la strada più comoda.

```bash
# Sul tuo host Proxmox — un comando, helper mantenuto dalla community:
bash -c "$(curl -fsSL https://raw.githubusercontent.com/community-scripts/ProxmoxVE/main/ct/hermesagent.sh)"
```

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

Serve una macchina Linux con un podman recente e una GPU compatibile (vedi *Requisiti*). Su una
macchina nuova:

```bash
curl -fsSL https://raw.githubusercontent.com/Y-Solo/mooch/main/install.sh | sudo bash
```

Oppure, se preferisci leggere prima di eseguire (ti consiglio di farlo):

```bash
git clone https://github.com/Y-Solo/mooch
cd mooch
less install.sh
sudo ./install.sh
```

L'installer spiega ogni passo mentre procede, controlla il tuo hardware e — alla fine — stampa un
piccolo **prompt che puoi incollare nell'Hermes Agent che ospiti sul tuo mini-PC sempre acceso**,
così impara da solo a parlare con questa macchina. Nessun file di configurazione da scrivere a mano.

Poi scegli un modello. Uno qualsiasi. Senza root, senza modifiche, senza liste di opzioni «approvate»:

```bash
mooch pull inkling-2-mini/SQ-10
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

Se vuoi i dettagli, sono tutti in questo repository: l'architettura, il contratto dell'API, il
modello di sicurezza e il ragionamento dietro ogni decisione.

## Scegliere i modelli

Non c'è di proposito **nessun catalogo da mantenere e nessun modello incluso**. Prendi quello che il
tuo hardware e la tua curiosità riescono a portare:

```bash
mooch pull qwen/IQ3_XXS          # scarica e cambia
mooch pull inkling-2-mini/SQ-15
mooch current                    # cosa e caricato
mooch ls                         # cosa hai scaricato
```

I modelli si scaricano al primo avvio. Il cambio ha effetto senza riavvio e senza root.

## Impostazioni (senza root, senza riavvio)

Due manopole contano ogni giorno, e vivono entrambe in un semplice file che puoi modificare senza
`sudo` — la modifica viene applicata entro pochi secondi:

```bash
mooch config                 # mostra le impostazioni attuali
mooch set idle 300           # spegni dopo 5 minuti di inattivita (default: 60)
mooch set idle 0             # non spegnere mai automaticamente
mooch set clients 192.168.1.20,127.0.0.1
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
sudo ./uninstall.sh         # oppure, una volta installato:  mooch uninstall
```

Tutto ciò che l'installer ha creato viene rimosso — l'account, le immagini, i modelli, la directory
condivisa e l'unica regola di sistema. `KEEP_DATA=1 sudo ./uninstall.sh` conserva il modello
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

---

*Traduzione italiana di [README.md](README.md). Il resto della documentazione (`SECURITY.md`,
`docs/`) è in inglese.*
