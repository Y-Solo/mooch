<p align="center"><img src="docs/assets/logo.svg" alt="MOOCH — Model On Otherwise-Chill Hardware" width="460"></p>

> 🌐 [English](README.md) · [Français](README.fr.md) · [Español](README.es.md) · **Deutsch** · [Português (BR)](README.pt-BR.md) · [Italiano](README.it.md) · [Nederlands](README.nl.md) · [Polski](README.pl.md)

# MOOCH

> Dein Gaming-PC, der nebenbei heimlich als lokaler KI-Server arbeitet.

<p align="center"><img src="docs/assets/hero.svg" alt="An always-on mini-PC wakes a sleeping gaming PC on demand" width="100%"></p>

---

## Warum es das gibt

Ein Gaming-PC ist ein kleines Wunder der Ingenieurskunst. Er verbringt außerdem den Großteil
seines Lebens bei 3 % Auslastung und wartet darauf, dass du endlich Freizeit hast.

Derweil bietet man dir zwei teure Antworten an: einen „KI-PC" kaufen — eine zweite Maschine, die
*nur* Inferenz macht — oder per Abo ein Stück vom Rechenzentrum eines anderen mieten, das jeden
Token mitzählt, den du tippst. Zwei zusätzliche Rechnungen, für Kapazität, die du nur ab und zu
brauchst.

Das ist verkehrt herum. Die teure Maschine steht schon unter deinem Schreibtisch, ausgeschaltet.

Den teuren Teil besitzt du schon. Eine moderne GPU ist genau die Hardware, die ein kleines
Sprachmodell will. Statt also eine neue Kiste zu kaufen: **lass die Kiste, die du hast, arbeiten,
während du sie nicht benutzt**:

- Niemand an der Tastatur? Sie bedient eine lokale KI über dein Netzwerk.
- Du setzt dich zum Spielen hin? Sie tritt sofort zur Seite — die GPU gehört dir, ohne Diskussion.
- Eine Weile braucht sie niemand? Sie schläft wieder ein, und dein Stromzähler hört auf, sie
  überhaupt zu bemerken.

Es ist dieselbe Idee wie ein freies Zimmer zu vermieten, während du arbeiten bist — nur ist der
Mieter ein Sprachmodell, es lässt nie Krümel auf der Arbeitsplatte und bezahlt dich in gesparten
Abos.

## Was es tut

- Betreibt ein lokales LLM auf deiner eigenen Hardware — über
  [Strata](https://github.com/Niko1221/Strata),
  [PolyStrata](https://github.com/simplexai-labs/PolyStrata) oder
  [llama.cpp](https://github.com/ggml-org/llama.cpp), deine Wahl — und spricht die **OpenAI-API**,
  für den **Hermes Agent** auf deiner immer laufenden Maschine und für jeden anderen Client, bei
  dem du eine Basis-URL einstellen kannst.
- Weckt den PC auf Anfrage per Wake-on-LAN-Paket — die übrige Zeit bleibt er **aus**.
- **Tritt zur Seite, sobald ein Mensch sich anmeldet.** Spielen und eine KI bedienen teilen sich
  eine GPU nicht elegant; diese hier kennt ihren Platz.
- **Schaltet sich bei Leerlauf selbst ab.** Wurde er für eine Anfrage geweckt und hat sich niemand
  angemeldet, schaltet er sich nach einer Weile wieder aus — kein Daemon, der nachts um zwei leise
  dein Büro wärmt.
- **Nichts verlässt dein Zuhause.** Keine Cloud, kein Konto, kein API-Schlüssel, niemand zählt
  deine Tokens.
- Die Installation braucht einmal `root`. Die Nutzung — Modelle wählen, Status prüfen,
  deinstallieren — braucht **gar kein** `root`.

## Ein Tag im Leben

```
08:12  Du startest den PC und meldest dich an, um Nachrichten zu lesen.  -> die KI bleibt aus, die GPU gehoert dir
09:00  Du gehst zur Arbeit.                                             -> du schaltest ihn selbst aus; er schaltet
                                                                           sich nur ab, wenn niemand angemeldet ist
14:30  Dein immer laufender Mini-PC braucht eine Antwort.               -> er weckt den PC, der das Modell laedt,
                                                                           antwortet und dann wieder einschlaeft
21:04  Du kommst heim und meldest dich zum Spielen an.                  -> die KI stoppt sofort; die GPU gehoert dir
22:40  Du meldest dich ab und gehst ins Bett.                           -> die KI kommt leise zurueck, kein Neustart noetig
```

## Das große Ganze: die Grundlast senken

Die interessante Zahl in einem Haushalt ist nicht die Spitze. Es ist die *Grundlast* — die Watt, die
du jede Stunde jedes Tages bezahlst, ob jemand da ist oder nicht.

Moderne Haushalte füllen sich leise mit ständig laufenden Kisten: ein NAS, ein Homelab-Host, ein
Smart-Home-Server. Zunehmend ist das ein kleiner Proxmox, den du ohnehin laufen lässt — und viele
davon laufen auf einem **Intel N100 oder Ähnlichem**, im Leerlauf bei etwa zehn Watt. Ein
Nachtlicht mit Meinung.

Setz einen Agenten auf diese Kiste, und sie wird leise nützlich: ein Befehl startet einen
**Hermes Agent** als LXC (community-gepflegtes Helfer-Skript unten), und schon hast du einen
Assistenten, der immer da ist — zum Preis einer Glühbirne.

Diese winzige Kiste kann kein ernsthaftes Modell betreiben, und sie sollte es auch nicht versuchen.
Hier kommt MOOCH ins Spiel: der Agent fragt nach seinem lokalen Modell, bekommt keine Antwort, und
ein kleines Stück MOOCH auf der immer laufenden Kiste weckt den Gaming-PC per Magic Packet. Die
Anfrage geht durch, die Antwort kommt zurück, und die große Maschine schläft sofort wieder ein.

Zwei Maschinen, jede tut, was sie gut kann:

- die kleine schläft nie und nippt kaum;
- die große wacht nur auf, um zu arbeiten.

Das Ergebnis ist ein Zuhause, dessen Verbrauchsboden genau dort bleibt, wo du ihn gesetzt hast — und
eine 400-Watt-GPU, die läuft, wenn sie sich ihren Unterhalt verdient, nicht weil Anlassen der
bequemste Weg war.

```bash
# Auf deinem Proxmox-Host:
bash -c "$(curl -fsSL https://raw.githubusercontent.com/community-scripts/ProxmoxVE/main/ct/hermesagent.sh)"
```

Das ist das community-gepflegte Helfer-Skript von [community-scripts.org](https://community-scripts.org/scripts/hermesagent):
ein Befehl, und es startet einen kleinen, unprivilegierten **Debian 13**-LXC auf Proxmox VE mit
Hermes Agent darin. Es gehört zu jenem Projekt, nicht zu MOOCH, und der Befehl folgt dessen
`main`-Branch — sieh auf seiner Seite nach, welche Version und Ressourcen du tatsächlich bekommst.

Richte dann das lokale Modell dieses Agenten auf MOOCH aus (siehe Hermes Agents *Local Models*).

- Hermes Agent Docs: <https://hermes-agent.nousresearch.com/docs>
- Proxmox-Helfer-Skript: <https://community-scripts.org/scripts/hermesagent>

## Und der Teil, den niemand überspringen sollte: Privatsphäre

Ein lokales Modell geht nicht nur um Watt.

Ein Agent wie Hermes hält deine Dateien, dein Gedächtnis, deinen Kalender, deine Zugänge, dein
Zuhause. Er weiß sehr viel über dich, und ihm ist sehr viel Zugriff anvertraut. Jeden dieser
Gedanken an ein Rechenzentrum zu schicken, das einem der größten Unternehmen der Welt gehört, ist —
sagen wir — ein *interessanter* Handel.

Das Modell zu Hause laufen zu lassen hält das Denken zu Hause. Das Gedächtnis des Agenten bleibt auf
deiner Platte, die Fragen verlassen nie dein LAN, und im Hintergrund tickt kein Zähler. Dein
Gaming-PC arbeitet vielleicht schwarz — aber er arbeitet *für dich*.

## Schnellstart

Du brauchst eine Linux-Maschine mit einem aktuellen podman und einer passenden GPU. Es wurde nur
auf **Fedora Atomic „Bluefin"** getestet — siehe *Voraussetzungen* für die ehrliche Version dieser
Aussage. Auf einer frischen Maschine:

```bash
d=$(mktemp -d) && curl -fsSL https://github.com/Y-Solo/mooch/releases/latest/download/mooch.tar.gz | tar xz -C "$d" && sudo "$d/mooch/install.sh"
```

Das holt die neueste **Release** — eine versiegelte Momentaufnahme, kein Branch: Was du bekommst, kann sich nicht unter dir ändern. Vor dem Ausführen prüfbar: siehe *Supply Chain* in [SECURITY.md](SECURITY.md).

Oder nimm den langen Weg — lies den Code und starte ihn aus dem Checkout:

```bash
git clone https://github.com/Y-Solo/mooch
cd mooch
less install.sh
sudo ./install.sh
```

Wenn danach etwas nicht stimmt: `sudo ./diag.sh` (im Checkout) geht die ganze Installation durch und sagt in klaren Worten, was es gefunden hat.

Der Installer erklärt jeden Schritt unterwegs, prüft deine Hardware und gibt am Ende einen kleinen
**Prompt aus, den du in den Hermes Agent einfügst, den du auf deinem immer laufenden Mini-PC
selbst hostest** — damit er von allein lernt, mit dieser Maschine zu sprechen. Keine
Konfigurationsdateien von Hand.

> **Der eine ehrliche Haken.** Dieser letzte Schritt wird *vom Agenten selbst* ausgeführt, also muss
> der Agent gerade laufen und denken — was bedeutet, dass er in diesem Moment noch ein Cloud-Modell
> braucht, weil es noch kein lokales gibt. Das ist der kleine Kompromiss im Design: einmal ein
> Cloud-Modell, um das lokale einzuführen. Getestet wurde mit **DeepSeek Flash**; ChatGPT, Gemini
> oder Claude sollten genauso gut funktionieren. Sobald MOOCH läuft, stell den Agenten darauf um,
> und er bleibt auf deiner Hardware.

Dann füge ein Modell zu deiner Bibliothek hinzu, **auf dem Gaming-PC** — irgendeines, ohne root und ohne etwas zu bearbeiten:

```bash
mooch pull inkling-2-mini/SQ-10        # auf dem Gaming-PC ausführen
```

Das ist der ganze Ritus.

## Wie es funktioniert (kurz)

```
   dein Mini-PC (Hermes Agent)  ──Magic Packet──▶  der Gaming-PC wacht auf
                                ──HTTP─────────▶  eine lokale KI antwortet
                                ──Stille───────▶  …und schläft wieder ein
```

<p align="center"><img src="docs/assets/flow.svg" alt="On-demand cycle: asleep, waking, serving, back to sleep" width="100%"></p>

<p align="center"><img src="docs/assets/architecture.svg" alt="Architecture: two rootless containers sharing a control directory" width="100%"></p>

Zwei kleine Container laufen unter einem eigenen, unprivilegierten Konto. Die KI lebt in einer Kiste
ohne Zugriff auf dein Home oder dein System; ein kleiner Controller überwacht deine Anmeldung und
schaltet die KI in dem Moment ab, in dem du dich anmeldest. Der Schnitt läuft über eine einfache
Datei, nicht über einen Socket — die kleinstmögliche Angriffsfläche.

**Wie man mit ihm spricht.** Die API ist die von OpenAI — `POST /v1/chat/completions`,
`POST /v1/responses`, `GET /v1/models`, Streaming inklusive — plus Anthropics `POST /v1/messages`.
Jeder Client, bei dem du eine Basis-URL einstellen kannst, funktioniert; den Modellnamen wählst du,
und der Schlüssel ist der, den du konfiguriert hast (oder irgendetwas, wenn du keinen gesetzt hast).
Es ist *kein* vollständiger OpenAI-Ersatz: keine Embeddings, keine Bilderzeugung, kein Audio. Und
die Adresse des Clients muss in der Allowlist stehen, wie alles andere.

Wenn du die Details willst, stehen sie alle in diesem Repository: das Sicherheitsmodell
([SECURITY.md](SECURITY.md)), die Kompatibilitätshinweise ([docs/COMPAT.md](docs/COMPAT.md)), die
Design-Überlegungen ([PUBLISHING.md](PUBLISHING.md)) und der Installer selbst, der jeden Schritt
erklärt.

## Modelle hinzufügen

Nimm, was deine Hardware und deine Neugier tragen:

```bash
mooch pull qwen/IQ3_XXS        # herunterladen und umschalten
mooch pull inkling-2-mini/SQ-15
mooch current                  # was geladen ist
mooch ls                       # was auf der Platte liegt, mit Größen
mooch rm inkling-2-mini-SQ-15  # löschen (fragt nach)
```

Lauf sie auf dem Gaming-PC: er ist die Maschine, die die Modelle hält. Sie werden beim ersten Start heruntergeladen, und das Umschalten wirkt ohne Neustart. Auflisten und Löschen brauchen ebenfalls kein `root`.

## Engines

Das Modell läuft in einem Container, und MOOCH ist es egal, welche Engine darin steckt. Drei sind
an Bord:

| Engine | Was es ist | Image |
|---|---|---|
| **strata** | Stratas eigene Packs — der getestete Weg | vorgebaut, gepinnt |
| **polystrata** | der Strata-Fork mit eigener Engine (GGUF, mehr Modelle) | auf deiner Maschine aus einem gepinnten Ref gebaut |
| **llamacpp** | llama.cpps Server, jedes GGUF von Hugging Face | vorgebaut, per Digest gepinnt |

Eine Engine ist eine **Datei**: `engines/<name>.conf`. Sie sagt, woher das Image kommt und wie man
sie startet — nichts an den Engines ist in MOOCH fest verdrahtet, also ist eine weitere
hinzuzufügen (sagen wir Ollama) nur das Ablegen einer Datei.

Wähle die, die die immer laufende Sitzung zur Installationszeit nutzt, und sieh oder ändere die
Präferenz später:

```bash
sudo ./install.sh --engine polystrata     # Standard: strata
mooch engines                             # was installiert ist und was jede ist
mooch set engine llamacpp                 # die Präferenz (anwenden mit: mooch restart)
```

Und vergleiche sie **in deiner eigenen Sitzung**, auf der GPU, ohne root — eine nach der anderen,
mit welcher Einstellung du willst:

```bash
mooch try --engine strata    inkling-2-mini/SQ-10
mooch try --engine llamacpp  ggml-org/Qwen3-0.6B-GGUF:Q8_0
mooch try --engine llamacpp --env LLAMA_ARG_CTX_SIZE=8192 --env LLAMA_ARG_N_GPU_LAYERS=99  <repo>:Q8_0
mooch try --stop
```

Jede Engine hält ihre Modelle in **einem gemeinsamen Speicher** (`/var/lib/mooch/data`), also gibt
es ein einziges `mooch ls` und ein einziges `mooch rm`. Engines, die **GGUF** lesen, teilen sich
außerdem einen Ordner (`/var/lib/mooch/data/gguf`): eine dort abgelegte `.gguf` ist für alle
sichtbar.

## Ein Modell in deiner eigenen Sitzung ausprobieren

`mooch try` fährt die *aktive* Engine in deiner eigenen Sitzung hoch (standardmäßig Strata — siehe
den Abschnitt Engines), auf demselben Modellspeicher und mit denselben Einstellungen — so kannst du
ein Modell bewerten oder justieren, während du an der Tastatur sitzt, und die LLM-Sitzung bedient
danach genau das, worauf du dich festgelegt hast:

```bash
mooch try inkling-2-mini/SQ-10   # in deiner Sitzung starten (GPU); gibt Endpunkt und Schlüssel aus
mooch try --stop                 # stoppen
```

Es ist ein ganz gewöhnlicher rootless-Container, betrieben als kleiner **systemd-User-Service, der
an deine grafische Sitzung gebunden ist**: der Endpunkt ist `http://127.0.0.1:8090/v1`
(OpenAI-kompatibel) und er wird **automatisch gestoppt, wenn du dich abmeldest**, und gibt die GPU
direkt an die LLM-Sitzung zurück — die von selbst wieder anläuft, kein Neustart. Er hält die GPU,
solange er läuft, also betreibe ihn nicht neben der LLM-Sitzung (die ist ohnehin pausiert, solange
du angemeldet bist). Der erste Lauf zieht das Strata-Image in deinen eigenen Speicher (~1,3 GB) und
lädt das Modell herunter, falls es noch nicht in der Bibliothek ist.

> **Einmalige Nacharbeit.** `mooch try` erreicht den gemeinsamen Speicher über die Gruppe `mooch`,
> und diese Gruppe muss in deiner *systemd-Sitzung* vorhanden sein — was erst nach einer
> vollständigen Neuanmeldung passiert. Also einmal nach der Installation: abmelden und wieder
> anmelden (oder neu starten). Ein einfaches `newgrp` reicht für den Service nicht. Fehlt die
> Gruppe, sagt `mooch try` es klar, statt still zu scheitern.

## Einstellungen (ohne root, ohne Neustart)

Zwei Schrauben zählen im Alltag, und beide liegen in einer einfachen Datei, die du ohne `sudo`
ändern kannst — die Änderung greift innerhalb von Sekunden:

```bash
mooch config                 # aktuelle Einstellungen anzeigen
mooch set idle 300           # nach 5 Minuten Leerlauf abschalten (Standard: 60)
mooch set idle 0             # nie automatisch abschalten
mooch set clients 192.168.1.20,127.0.0.1
mooch status                 # läuft es, und was der entfernte Agent anfragen darf
mooch logs                   # das LLM- + Controller-Log mitlesen
```

Der Installer fragt diese Frist während der Installation ab; ändere sie später jederzeit mit
`mooch set idle <Sekunden>`.

## Voraussetzungen

- Linux mit **podman ≥ 4.4** (rootless) — der Installer sagt dir in klaren Worten, was fehlt und
  genau wie man es behebt.
- Eine GPU, die das lokale Modell nutzen kann (der Installer wählt die passende Engine-Variante für
  dich).

> **Ehrlicher Hinweis.** Dies wurde auf **Fedora Atomic „Bluefin"** gebaut und getestet — einem
> unveränderlichen, bootc-basierten GNOME-System. Es ist *darauf ausgelegt*, auch auf anderen
> Distributionen (Rolling, LTS, unveränderlich) zu laufen, weil alles in Containern und außerhalb
> von `/usr` bleibt, aber das ist ungeprüft. Wenn du es woanders probierst, wäre eine Notiz zum
> Ergebnis wirklich hilfreich.

## Deinstallieren

Nichts hier ist darauf ausgelegt, dich festzuhalten:

```bash
mooch uninstall
```

Alles, was der Installer angelegt hat, wird entfernt — das Konto, die Images, die Modelle, das
gemeinsame Verzeichnis und die zwei Systemdateien. `KEEP_DATA=1 sudo ./uninstall.sh` behält dein
heruntergeladenes Modell, falls du zurückkommst.

## Sicherheit in einem Atemzug

Nur dein LAN kommt heran, und nur von den Adressen, die du freigibst. Die KI läuft isoliert: kein
Systembus, kein Home, schreibgeschütztes Dateisystem. Eine polkit-Regel und ein Helfer sind alle
beteiligten Rechte. Die Details — und wie man eine Release-Signatur prüft — stehen in
[SECURITY.md](SECURITY.md).

## Mitwirken

Ideen, Fehlerberichte und Notizen wie „läuft auf meiner Distro" sind willkommen — öffne ein Issue und
sag Hallo. Wenn du hier bist, weil auch du ein schlechtes Gewissen hattest, als eine gute GPU
untätig war, bist du unter Freunden.

## Lizenz

MIT — siehe [LICENSE](LICENSE). Nimm es, führe es aus, ändere es, verbreite es. Beschuldige uns nur
nicht, wenn deine Stromrechnung eine Persönlichkeit entwickelt.
