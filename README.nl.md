<p align="center"><img src="docs/assets/logo.svg" alt="MOOCH — Model On Otherwise-Chill Hardware" width="460"></p>

> 🌐 [English](README.md) · [Français](README.fr.md) · [Español](README.es.md) · [Deutsch](README.de.md) · [Português (BR)](README.pt-BR.md) · [Italiano](README.it.md) · **Nederlands** · [Polski](README.pl.md)

# MOOCH

> Je gaming-pc, die stiekem dienstdoet als lokale AI-server.

<p align="center"><img src="docs/assets/hero.svg" alt="An always-on mini-PC wakes a sleeping gaming PC on demand" width="100%"></p>

---

## Waarom dit bestaat

Een gaming-pc is een klein wonder van techniek. Hij brengt ook het grootste deel van zijn leven door
op 3 % belasting, wachtend tot jij eindelijk vrije tijd hebt.

Ondertussen krijg je twee dure antwoorden voorgeschoteld: koop een "AI-pc" — een tweede machine die
*alleen* inferentie doet — of huur per abonnement een stukje van andermans datacenter, dat elke token
die je typt meetelt. Twee extra rekeningen, voor capaciteit die je maar af en toe nodig hebt.

Dat is de verkeerde kant op. De dure machine staat al onder je bureau, uitgeschakeld.

Het dure deel heb je al. Een moderne GPU is precies de hardware die een klein taalmodel wil. Dus in
plaats van een nieuwe doos te kopen: **laat de doos die je hebt werken terwijl jij hem niet
gebruikt**:

- Niemand achter het toetsenbord? Hij bedient een lokale AI via je netwerk.
- Je gaat zitten spelen? Hij gaat direct opzij — de GPU is van jou, zonder discussie.
- Even heeft niemand hem nodig? Hij gaat weer slapen, en je energiemeter merkt niet eens meer dat
  hij bestaat.

Het is hetzelfde idee als een kamer verhuren terwijl je aan het werk bent — alleen is de huurder een
taalmodel, laat hij nooit kruimels op het aanrecht achter en betaalt hij je in bespaarde
abonnementen.

## Wat het doet

- Draait een lokaal LLM op je eigen hardware — via [Strata](https://github.com/Niko1221/Strata),
  [PolyStrata](https://github.com/simplexai-labs/PolyStrata) of
  [llama.cpp](https://github.com/ggml-org/llama.cpp), jouw keuze — en spreekt de **OpenAI-API**,
  zodat de **Hermes Agent** op je machine die altijd aan staat hem als model kan gebruiken — en zo
  ook elke andere client waarin je een basis-URL kunt instellen.
- Maakt de pc op verzoek wakker met een Wake-on-LAN-pakket — de rest van de tijd blijft hij **uit**.
- **Gaat opzij op het moment dat een mens inlogt.** Gamen en een AI bedienen delen niet sierlijk één
  GPU; deze kent zijn plaats.
- **Schakelt zichzelf uit bij inactiviteit.** Als hij voor een verzoek wakker is gemaakt en er is
  niemand ingelogd, schakelt hij zichzelf na een vertraging weer uit — geen daemon die 's nachts om
  twee uur je kantoor stilletjes verwarmt.
- **Niets verlaat je huis.** Geen cloud, geen account, geen API-sleutel, niemand die je tokens telt.
- Installeren vereist één keer `root`. Gebruiken — modellen kiezen, status bekijken, verwijderen —
  vereist helemaal **geen** `root`.

## Een dag uit het leven

```
08:12  Je start de pc op en logt in om het nieuws te lezen.      -> de AI blijft uit, de GPU is van jou
09:00  Je gaat naar je werk.                                     -> je zet hem zelf uit; hij schakelt zichzelf
                                                                    alleen uit als niemand is ingelogd
14:30  Je mini-pc die altijd aan staat heeft een antwoord nodig. -> hij wekt de pc, die het model laadt,
                                                                    antwoordt en weer in slaap valt
21:04  Je komt thuis en logt in om te spelen.                    -> de AI stopt meteen; de GPU is van jou
22:40  Je logt uit en gaat naar bed.                             -> de AI komt stilletjes terug, geen herstart nodig
```

## Het grotere plaatje: de basislast verlagen

Het interessante getal in een huis is niet de piek. Het is de *basis* — de watts die je elk uur van
elke dag betaalt, of er nu iemand thuis is of niet.

Moderne huizen lopen stilletjes vol met machines die altijd aan staan: een NAS, een homelab-host, een
domotica-server. Steeds vaker is dat een kleine Proxmox die je toch al laat draaien — en veel ervan
draaien op een **Intel N100 of vergelijkbaar**, in rust rond de tien watt. Een nachtlampje met een
mening.

Zet een agent op die doos en hij wordt stilletjes nuttig: één commando start een **Hermes Agent** als
LXC (door de community onderhouden helper, hieronder), en je hebt een assistent die er altijd is,
voor de prijs van een gloeilamp.

Dat kleine doosje kan geen serieus model draaien, en dat moet het ook niet proberen. Hier komt MOOCH
in beeld: de agent vraagt om zijn lokale model, krijgt geen antwoord, en een klein stukje MOOCH op de
machine die altijd aan staat wekt de gaming-pc met een magic packet. Het verzoek gaat door, het
antwoord komt terug, en de grote machine gaat meteen weer slapen.

Twee machines, elk doen waar ze goed in zijn:

- de kleine slaapt nooit en nipt nauwelijks;
- de grote wordt alleen wakker om te werken.

Het resultaat is een huis waarvan de ondergrens van het verbruik blijft waar jij hem zet — en een
GPU van 400 watt die draait wanneer hij zijn kost verdient, niet omdat aan laten staan de makkelijkste
weg was.

```bash
# Op je Proxmox-host:
bash -c "$(curl -fsSL https://raw.githubusercontent.com/community-scripts/ProxmoxVE/main/ct/hermesagent.sh)"
```

Dat is de community-helper van [community-scripts.org](https://community-scripts.org/scripts/hermesagent):
één commando, en hij zet een kleine, onbevoorrechte **Debian 13** LXC op Proxmox VE op met Hermes
Agent erin. Hij hoort bij dat project, niet bij MOOCH, en het commando volgt zijn `main`-branch — zie
zijn pagina voor de versie en de resources die je echt krijgt.

Wijs daarna het lokale model van die agent naar MOOCH (zie de *Local Models*-gids van Hermes Agent).

- Hermes Agent-docs: <https://hermes-agent.nousresearch.com/docs>
- Proxmox-helper: <https://community-scripts.org/scripts/hermesagent>

## En het deel dat niemand zou moeten overslaan: privacy

Een lokaal model gaat niet alleen over watts.

Een agent als Hermes beheert je bestanden, je geheugen, je agenda, je inloggegevens, je huis. Hij
weet heel veel over je, en hem is heel veel toegang toevertrouwd. Elk van die gedachten naar een
datacenter sturen dat eigendom is van een van de grootste bedrijven ter wereld is, laten we zeggen,
een *interessante* ruil.

Het model thuis draaien houdt het denken thuis. Het geheugen van de agent blijft op je schijf, de
vragen verlaten nooit je netwerk, en er tikt op de achtergrond geen meter. Je gaming-pc werkt
misschien zwart — maar hij werkt *voor jou*.

## Snelstart

Je hebt een Linux-machine nodig met een recente podman en een geschikte GPU. Hij is alleen getest op
**Fedora Atomic "Bluefin"** — zie *Vereisten* voor de eerlijke versie van die bewering. Op een schone
machine:

```bash
d=$(mktemp -d) && curl -fsSL https://github.com/Y-Solo/mooch/releases/latest/download/mooch.tar.gz | tar xz -C "$d" && sudo "$d/mooch/install.sh"
```

Dat haalt de nieuwste **release** op — een verzegelde momentopname, geen branch, dus wat je krijgt kan niet onder je voeten veranderen. Je kunt het controleren vóór het uitvoeren: zie *Supply chain* in [SECURITY.md](SECURITY.md).

Of neem de lange weg — lees de code en voer hem uit vanuit de checkout:

```bash
git clone https://github.com/Y-Solo/mooch
cd mooch
less install.sh
sudo ./install.sh
```

Als er daarna iets misgaat, loopt `sudo ./diag.sh` (in de checkout) de hele installatie na en zegt in duidelijke taal wat het vond.

De installer legt elke stap onderweg uit, controleert je hardware en print aan het eind een kleine
**prompt die je kunt plakken in de Hermes Agent die je zelf host op je altijd aanwezige mini-pc**,
zodat hij vanzelf leert met deze machine te praten. Geen configuratiebestanden om met de hand
schrijven.

> **De ene eerlijke adder onder het gras.** Die laatste stap wordt *door de agent zelf* uitgevoerd,
> dus de agent moet op dat moment draaien en denken — wat betekent dat hij dan nog een cloudmodel
> nodig heeft, want er is nog geen lokaal model. Dat is het kleine compromis in het ontwerp: één keer
> een cloudmodel, om het lokale model te introduceren. Het is getest met **DeepSeek Flash**; ChatGPT,
> Gemini of Claude zouden net zo goed moeten werken. Zodra MOOCH draait, schakel je de agent over en
> blijft hij op jouw hardware.

Voeg dan een model toe aan je bibliotheek, **op de gaming-pc** — welk model dan ook, zonder root en zonder iets te bewerken:

```bash
mooch pull inkling-2-mini/SQ-10        # uitvoeren OP de gaming-pc
```

Dat is het hele ritueel.

## Hoe het werkt (korte versie)

```
   je mini-pc (Hermes Agent)  ──magic packet──▶  de gaming-pc wordt wakker
                             ──HTTP───────────▶  een lokale AI antwoordt
                             ──stilte─────────▶  …en hij gaat weer slapen
```

<p align="center"><img src="docs/assets/flow.svg" alt="On-demand cycle: asleep, waking, serving, back to sleep" width="100%"></p>

<p align="center"><img src="docs/assets/architecture.svg" alt="Architecture: two rootless containers sharing a control directory" width="100%"></p>

Twee kleine containers draaien onder een toegewijde, onbevoorrechte account. De AI leeft in een doos
zonder toegang tot je home of je systeem; een kleine controller houdt je login in de gaten en zet de
AI uit op het moment dat je inlogt. Het afsnijden gebeurt via een gewoon bestand, niet via een
socket — het kleinst mogelijke oppervlak.

**Hoe je ermee praat.** De API is de OpenAI-API — `POST /v1/chat/completions`, `POST /v1/responses`,
`GET /v1/models`, streaming inbegrepen — plus Anthropic's `POST /v1/messages`. Elke client waarin je
een basis-URL kunt instellen werkt; de modelnaam kies je zelf, en de sleutel is degene die je hebt
geconfigureerd (of zomaar iets, als je er geen hebt ingesteld). Het is *geen* volledige vervanging
van OpenAI: geen embeddings, geen beeldgeneratie, geen audio. En het adres van de client moet in de
allowlist staan, net als al het andere.

Wil je de details? Ze staan allemaal in deze repository: het beveiligingsmodel
([SECURITY.md](SECURITY.md)), de compatibiliteitsnotities ([docs/COMPAT.md](docs/COMPAT.md)), de
ontwerpredeneringen ([PUBLISHING.md](PUBLISHING.md)) en de installer zelf, die elke stap uitlegt.

## Modellen toevoegen

Neem wat je hardware en je nieuwsgierigheid aankunnen:

```bash
mooch pull qwen/IQ3_XXS        # downloaden en wisselen
mooch pull inkling-2-mini/SQ-15
mooch current                  # wat geladen is
mooch ls                       # wat op schijf staat, met groottes
mooch rm inkling-2-mini-SQ-15  # verwijderen (vraagt eerst)
```

Voer ze uit op de gaming-pc: dat is de machine die de modellen bevat. Ze worden bij de eerste start gedownload en het wisselen werkt zonder herstart. Vermelden en verwijderen vragen ook geen `root`.

## Engines

Het model draait in een container, en het maakt MOOCH niet uit welke engine erin zit. Er worden er
drie meegeleverd:

| Engine | Wat het is | Image |
|---|---|---|
| **strata** | Strata's eigen packs — het geteste pad | voorgebouwd, gepind |
| **polystrata** | de Strata-fork met zijn eigen engine (GGUF, meer modellen) | op je machine gebouwd vanaf een gepinde ref |
| **llamacpp** | llama.cpp's server, elke GGUF van Hugging Face | voorgebouwd, digest-gepind |

Een engine is een **bestand**: `engines/<name>.conf`. Het zegt waar de image vandaan komt en hoe je
hem start — niets over engines is in MOOCH gecodeerd, dus er een toevoegen (Ollama, zeg) is een
bestand neerleggen.

Kies welke de sessie die altijd aan staat draait tijdens de installatie, en bekijk of wijzig de
voorkeur later:

```bash
sudo ./install.sh --engine polystrata     # default: strata
mooch engines                             # what is installed, and what each one is
mooch set engine llamacpp                 # the preference (apply it with: mooch restart)
```

En vergelijk ze **in je eigen sessie**, op de GPU, zonder root — de een na de ander, met welke
instelling je maar wilt:

```bash
mooch try --engine strata    inkling-2-mini/SQ-10
mooch try --engine llamacpp  ggml-org/Qwen3-0.6B-GGUF:Q8_0
mooch try --engine llamacpp --env LLAMA_ARG_CTX_SIZE=8192 --env LLAMA_ARG_N_GPU_LAYERS=99  <repo>:Q8_0
mooch try --stop
```

Elke engine bewaart zijn modellen in **één gedeeld volume** (`/var/lib/mooch/data`), dus er is één
`mooch ls` en één `mooch rm`. Engines die **GGUF** lezen delen ook één map
(`/var/lib/mooch/data/gguf`): een `.gguf` die je daar neerlegt is voor allemaal zichtbaar.

## Een model uitproberen in je eigen sessie

`mooch try` draait de *actieve* engine in je eigen sessie (standaard Strata — zie de sectie
Engines), op dezelfde modelopslag en met dezelfde instellingen — zodat je een model kunt
benchmarken, of afstellen, terwijl je achter het toetsenbord zit, en de LLM-sessie daarna precies
serveert wat je hebt gekozen:

```bash
mooch try inkling-2-mini/SQ-10   # start het in je sessie (GPU); print het endpoint en de sleutel
mooch try --stop                 # stop het
```

Het is een gewone rootless container, gedraaid als een kleine **systemd-gebruikersservice gebonden aan
je grafische sessie**: het endpoint is `http://127.0.0.1:8090/v1` (OpenAI-compatibel) en hij wordt
**automatisch gestopt wanneer je uitlogt**, waarmee de GPU meteen teruggaat naar de LLM-sessie — die
vanzelf hervat, geen herstart. Hij houdt de GPU vast zolang hij draait, dus draai hem niet naast de
LLM-sessie (die toch gepauzeerd is terwijl je ingelogd bent). De eerste run trekt de Strata-image naar
je eigen opslag (~1,3 GB) en downloadt het model als het nog niet in de bibliotheek staat.

> **Eenmalige afwerking.** `mooch try` bereikt de gedeelde opslag via de groep `mooch`, en die groep
> moet aanwezig zijn in je *systemd-sessie* — wat pas gebeurt na een volledige herlogin. Dus, één keer
> na installatie: log uit en weer in (of herstart). Een gewone `newgrp` is niet genoeg voor de service.
> Als de groep ontbreekt, zegt `mooch try` dat ronduit in plaats van stilletjes te falen.

## Instellingen (geen root, geen herstart)

Twee knoppen doen er dagelijks toe, en beide staan in een gewoon bestand dat je zonder `sudo` kunt
aanpassen — de wijziging wordt binnen enkele seconden toegepast:

```bash
mooch config                 # huidige instellingen tonen
mooch set idle 300           # na 5 minuten inactiviteit uitschakelen (standaard: 60)
mooch set idle 0             # nooit automatisch uitschakelen
mooch set clients 192.168.1.20,127.0.0.1
mooch status                 # draait het, en wat de externe agent mag vragen
mooch logs                   # het LLM- en controllerlog volgen
```

De installer vraagt deze vertraging tijdens de installatie; wijzig hem later wanneer je wilt met
`mooch set idle <seconden>`.

## Vereisten

- Linux met **podman ≥ 4.4** (rootless) — de installer vertelt je in duidelijke taal wat er ontbreekt
  en precies hoe je het oplost.
- Een GPU die het lokale model kan gebruiken (de installer kiest de juiste engine-variant voor je).

> **Eerlijke waarschuwing.** Dit is gebouwd en getest op **Fedora Atomic "Bluefin"** — een
> onveranderlijk, op bootc gebaseerd GNOME-systeem. Het is *ontworpen* om ook op andere distributies
> (rolling, LTS, onveranderlijk) te werken, omdat alles in containers en buiten `/usr` blijft, maar
> dat is onbewezen. Als je het elders probeert, is een notitie over hoe het ging echt nuttig.

## Verwijderen

Niets hier is ontworpen om je vast te houden:

```bash
mooch uninstall
```

Alles wat de installer heeft aangemaakt wordt verwijderd — de account, de images, de modellen, de
gedeelde map en de twee systeembestanden. `KEEP_DATA=1 sudo ./uninstall.sh` bewaart je gedownloade
model als je van plan bent terug te komen.

## Beveiliging in één adem

Alleen je netwerk kan erbij, en alleen vanaf de adressen die je toestaat. De AI draait geïsoleerd:
geen systeembus, geen home, alleen-lezen bestandssysteem. Eén polkit-regel en één helper zijn alle
rechten die erbij betrokken zijn. De details — en hoe je een release-signatuur verifieert — staan in
[SECURITY.md](SECURITY.md).

## Bijdragen

Ideeën, bugmeldingen en notities als "het werkte op mijn distro" zijn welkom — open een issue en zeg
hallo. Als je hier bent omdat ook jij je een beetje schuldig voelde bij het zien van een goede GPU
die niets deed, dan ben je onder vrienden.

## Licentie

MIT — zie [LICENSE](LICENSE). Neem het, draai het, verander het, verspreid het. Geef ons alleen niet
de schuld als je energierekening een persoonlijkheid ontwikkelt.