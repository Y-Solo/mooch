<p align="center"><img src="docs/assets/logo.svg" alt="MOOCH — Model On Otherwise-Chill Hardware" width="460"></p>

> 🌐 [English](README.md) · [Français](README.fr.md) · [Español](README.es.md) · [Deutsch](README.de.md) · [Português (BR)](README.pt-BR.md) · [Italiano](README.it.md) · **Nederlands** · [Polski](README.pl.md)

# MOOCH

> Je gaming-pc, die stiekem dienstdoet als lokale AI-server.

<p align="center"><img src="docs/assets/hero.svg" alt="An always-on mini-PC wakes a sleeping gaming PC on demand" width="100%"></p>

---

## Waarom dit bestaat

Een gaming-pc is een klein wonder van techniek. Hij brengt ook het grootste deel van zijn leven door
op 3 % belasting, wachtend tot jij eindelijk vrije tijd hebt.

Ondertussen verkoopt men je een "AI-pc" — een tweede, dure machine die *alleen* inferentie doet — of
een maandabonnement dat je een stukje van andermans datacenter verhuurt en stilletjes elke token
meetelt die je typt. Beide kosten geld. Het tweede kost zelfs twee keer stroom: één keer om je
spelcomputer ongebruikt te laten draaien, en één keer om de machine te laten draaien die je kocht
omdat de eerste niets deed.

Dat stond op zijn kop.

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

- Draait een lokaal LLM op je eigen hardware (via [Strata](https://github.com/Niko1221/Strata)),
  bereikbaar voor elke OpenAI-compatibele client op je netwerk.
- Maakt de pc op verzoek wakker met een Wake-on-LAN-pakket — de rest van de tijd blijft hij **uit**.
- **Gaat opzij op het moment dat een mens inlogt.** Gamen en een AI bedienen delen niet sierlijk één
  GPU; deze kent zijn plaats.
- **Schakelt zichzelf uit bij inactiviteit.** Geen daemon die 's nachts om twee uur je kantoor
  verwarmt.
- **Niets verlaat je huis.** Geen cloud, geen account, geen API-sleutel, niemand die je tokens telt.
- Installeren vereist één keer `root`. Gebruiken — modellen kiezen, status bekijken, verwijderen —
  vereist helemaal **geen** `root`.

## Een dag uit het leven

```
08:12  Je start de pc op en logt in om het nieuws te lezen.  -> de AI blijft uit, de GPU is van jou
09:00  Je gaat naar je werk.                                 -> de pc schakelt zichzelf uit
14:30  Je andere machine heeft een antwoord nodig.           -> hij stuurt een magic packet; de pc
                                                                wordt wakker, laadt het model,
                                                                antwoordt en gaat weer slapen
21:04  Je komt thuis en logt in om te spelen.                -> de AI gaat midden in een zin opzij
21:05  Je game bezit de hele GPU.                            -> zoals het hoort
23:40  Je zet alles uit.                                     -> alles slaapt al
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
in beeld: de kleine, altijd aanwezige agent **maakt de gaming-pc alleen wakker als er echt een model
nodig is**, haalt het antwoord op, en de grote machine gaat meteen weer slapen.

Twee machines, elk doen waar ze goed in zijn:

- de kleine slaapt nooit en nipt nauwelijks;
- de grote wordt alleen wakker om te werken.

Het resultaat is een huis waarvan de ondergrens van het verbruik blijft waar jij hem zet — en een
GPU van 400 watt die draait wanneer hij zijn kost verdient, niet omdat aan laten staan de makkelijkste
weg was.

```bash
# Op je Proxmox-host — één commando, door de community onderhouden helper:
bash -c "$(curl -fsSL https://raw.githubusercontent.com/community-scripts/ProxmoxVE/main/ct/hermesagent.sh)"
```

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

Je hebt een Linux-machine nodig met een recente podman en een geschikte GPU (zie *Vereisten*). Op een
schone machine:

```bash
curl -fsSL https://raw.githubusercontent.com/Y-Solo/mooch/main/install.sh | sudo bash
```

Of, als je liever eerst leest voordat je uitvoert (doe dat alsjeblieft):

```bash
git clone https://github.com/Y-Solo/mooch
cd mooch
less install.sh
sudo ./install.sh
```

De installer legt elke stap onderweg uit, controleert je hardware en print aan het eind een kleine
**prompt die je kunt plakken in de Hermes Agent die je zelf host op je altijd aanwezige mini-pc**,
zodat hij vanzelf leert met deze machine te praten. Geen configuratiebestanden om met de hand te
schrijven.

Kies daarna een model. Elk model. Geen root, geen aanpassingen, geen lijst met "goedgekeurde"
opties:

```bash
mooch pull inkling-2-mini/SQ-10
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

Wil je de details? Ze staan allemaal in deze repository: de architectuur, het API-contract, het
beveiligingsmodel en de reden achter elke beslissing.

## Modellen kiezen

Er is bewust **geen catalogus te onderhouden en geen model meegeleverd**. Neem wat je hardware en je
nieuwsgierigheid aankunnen:

```bash
mooch pull qwen/IQ3_XXS          # downloaden en wisselen
mooch pull inkling-2-mini/SQ-15
mooch current                    # wat er geladen is
mooch ls                         # wat je hebt gedownload
```

Modellen worden bij de eerste start gedownload. Wisselen werkt zonder herstart en zonder root.

## Instellingen (geen root, geen herstart)

Twee knoppen doen er dagelijks toe, en beide staan in een gewoon bestand dat je zonder `sudo` kunt
aanpassen — de wijziging wordt binnen enkele seconden toegepast:

```bash
mooch config                 # huidige instellingen tonen
mooch set idle 300           # na 5 minuten inactiviteit uitschakelen (standaard: 60)
mooch set idle 0             # nooit automatisch uitschakelen
mooch set clients 192.168.1.20,127.0.0.1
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
sudo ./uninstall.sh         # of, eenmaal geinstalleerd:  mooch uninstall
```

Alles wat de installer heeft aangemaakt wordt verwijderd — de account, de images, de modellen, de
gedeelde map en de enkele systeemregel. `KEEP_DATA=1 sudo ./uninstall.sh` bewaart je gedownloade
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

---

*Nederlandse vertaling van [README.md](README.md). De rest van de documentatie (`SECURITY.md`,
`docs/`) is in het Engels.*
