<p align="center"><img src="docs/assets/logo.svg" alt="MOOCH — Model On Otherwise-Chill Hardware" width="460"></p>

> 🌐 [English](README.md) · [Français](README.fr.md) · [Español](README.es.md) · **Deutsch** · [Português (BR)](README.pt-BR.md) · [Italiano](README.it.md) · [Nederlands](README.nl.md) · [Polski](README.pl.md)

# MOOCH

> Dein Gaming-PC, der nebenbei heimlich als lokaler KI-Server arbeitet.

<p align="center"><img src="docs/assets/hero.svg" alt="An always-on mini-PC wakes a sleeping gaming PC on demand" width="100%"></p>

---

## Warum es das gibt

Ein Gaming-PC ist ein kleines Wunder der Ingenieurskunst. Er verbringt außerdem den Großteil
seines Lebens bei 3 % Auslastung und wartet darauf, dass du endlich Freizeit hast.

Derweil verkauft man dir einen „KI-PC" — eine zweite, teure Maschine, die *nur* Inferenz macht —
oder ein Monatsabo, das dir ein Stück vom Rechenzentrum eines anderen vermietet und dabei leise
jeden Token mitzählt, den du tippst. Beides kostet Geld. Das Zweite kostet sogar zweimal Strom:
einmal, um deinen Spielrechner im Leerlauf laufen zu lassen, und einmal, um die Maschine zu
betreiben, die du gekauft hast, weil die erste nichts tat.

Das war verkehrt herum.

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

- Betreibt ein lokales LLM auf deiner eigenen Hardware (über
  [Strata](https://github.com/Niko1221/Strata)), erreichbar für jeden OpenAI-kompatiblen Client
  in deinem LAN.
- Weckt den PC auf Anfrage per Wake-on-LAN-Paket — die übrige Zeit bleibt er **aus**.
- **Tritt zur Seite, sobald ein Mensch sich anmeldet.** Spielen und eine KI bedienen teilen sich
  eine GPU nicht elegant; diese hier kennt ihren Platz.
- **Schaltet sich bei Leerlauf selbst ab.** Kein Daemon, der nachts um zwei dein Büro wärmt.
- **Nichts verlässt dein Zuhause.** Keine Cloud, kein Konto, kein API-Schlüssel, niemand zählt
  deine Tokens.
- Die Installation braucht einmal `root`. Die Nutzung — Modelle wählen, Status prüfen,
  deinstallieren — braucht **gar kein** `root`.

## Ein Tag im Leben

```
08:12  Du startest den PC und meldest dich an, um Nachrichten zu lesen.  -> die KI bleibt aus, die GPU gehoert dir
09:00  Du gehst zur Arbeit.                                             -> der PC schaltet sich selbst ab
14:30  Deine andere Maschine braucht eine Antwort.                      -> sie sendet ein Magic Packet; der PC
                                                                           wacht auf, laedt das Modell, antwortet
                                                                           und schlaeft wieder ein
21:04  Du kommst heim und meldest dich zum Spielen an.                  -> die KI tritt mitten im Satz zur Seite
21:05  Dein Spiel besitzt die ganze GPU.                                -> wie es sein soll
23:40  Du faehrst alles herunter.                                       -> alles schlaeft bereits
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
Hier kommt MOOCH ins Spiel: der kleine, immer laufende Agent **weckt den Gaming-PC nur, wenn ein
echtes Modell gebraucht wird**, holt seine Antwort, und die große Maschine schläft sofort wieder
ein.

Zwei Maschinen, jede tut, was sie gut kann:

- die kleine schläft nie und nippt kaum;
- die große wacht nur auf, um zu arbeiten.

Das Ergebnis ist ein Zuhause, dessen Verbrauchsboden genau dort bleibt, wo du ihn gesetzt hast — und
eine 400-Watt-GPU, die läuft, wenn sie sich ihren Unterhalt verdient, nicht weil Anlassen der
bequemste Weg war.

```bash
# Auf deinem Proxmox-Host — ein Befehl, community-gepflegtes Helfer-Skript:
bash -c "$(curl -fsSL https://raw.githubusercontent.com/community-scripts/ProxmoxVE/main/ct/hermesagent.sh)"
```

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

Du brauchst eine Linux-Maschine mit einem aktuellen podman und einer passenden GPU (siehe
*Voraussetzungen*). Auf einer frischen Maschine:

```bash
curl -fsSL https://raw.githubusercontent.com/Y-Solo/mooch/main/install.sh | sudo bash
```

Oder, wenn du lieber erst liest, bevor du ausführst (bitte tu das):

```bash
git clone https://github.com/Y-Solo/mooch
cd mooch
less install.sh
sudo ./install.sh
```

Der Installer erklärt jeden Schritt unterwegs, prüft deine Hardware und gibt am Ende einen kleinen
**Prompt aus, den du in den Hermes Agent einfügst, den du auf deinem immer laufenden Mini-PC
selbst hostest** — damit er von allein lernt, mit dieser Maschine zu sprechen. Keine
Konfigurationsdateien von Hand.

Dann wähle ein Modell. Irgendeines. Ohne root, ohne Bearbeiten, ohne Liste „zugelassener" Optionen:

```bash
mooch pull inkling-2-mini/SQ-10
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

Wenn du die Details willst: sie stehen alle in diesem Repository — die Architektur, der
API-Vertrag, das Sicherheitsmodell und die Begründung hinter jeder Entscheidung.

## Modelle wählen

Es gibt bewusst **keinen Katalog zu pflegen und kein mitgeliefertes Modell**. Nimm, was deine
Hardware und deine Neugier tragen:

```bash
mooch pull qwen/IQ3_XXS          # herunterladen und umschalten
mooch pull inkling-2-mini/SQ-15
mooch current                    # was geladen ist
mooch ls                         # was du geholt hast
```

Modelle werden beim ersten Start heruntergeladen. Das Umschalten wirkt ohne Neustart und ohne root.

## Einstellungen (ohne root, ohne Neustart)

Zwei Schrauben zählen im Alltag, und beide liegen in einer einfachen Datei, die du ohne `sudo`
ändern kannst — die Änderung greift innerhalb von Sekunden:

```bash
mooch config                 # aktuelle Einstellungen anzeigen
mooch set idle 300           # nach 5 Minuten Leerlauf abschalten (Standard: 60)
mooch set idle 0             # nie automatisch abschalten
mooch set clients 192.168.1.20,127.0.0.1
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
sudo ./uninstall.sh         # oder, wenn installiert:  mooch uninstall
```

Alles, was der Installer angelegt hat, wird entfernt — das Konto, die Images, die Modelle, das
gemeinsame Verzeichnis und die einzige Systemregel. `KEEP_DATA=1 sudo ./uninstall.sh` behält dein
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

---

*Deutsche Übersetzung von [README.md](README.md). Der Rest der Dokumentation (`SECURITY.md`,
`docs/`) ist auf Englisch.*
