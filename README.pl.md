<p align="center"><img src="docs/assets/logo.svg" alt="MOOCH — Model On Otherwise-Chill Hardware" width="460"></p>

> 🌐 [English](README.md) · [Français](README.fr.md) · [Español](README.es.md) · [Deutsch](README.de.md) · [Português (BR)](README.pt-BR.md) · [Italiano](README.it.md) · [Nederlands](README.nl.md) · **Polski**

# MOOCH

> Twój komputer do gier, który po cichu pracuje jako lokalny serwer AI.

<p align="center"><img src="docs/assets/hero.svg" alt="An always-on mini-PC wakes a sleeping gaming PC on demand" width="100%"></p>

---

## Dlaczego to istnieje

Komputer do gier to mały cud inżynierii. Spędza też większość życia przy 3 % obciążenia, czekając, aż
w końcu będziesz mieć wolny czas.

W międzyczasie wmawia się ci „komputer AI" — drugą, drogą maszynę, która robi *wyłącznie* wnioskowanie
— albo miesięczny abonament, który wynajmuje ci kawałek cudzego centrum danych i po cichu liczy każdy
token, który wpiszesz. Jedno i drugie kosztuje pieniądze. To drugie kosztuje nawet prąd podwójnie:
raz, żeby trzymać bezczynną wieżę do gier włączoną, a raz, żeby trzymać maszynę, którą kupiłeś, bo
pierwsza nic nie robiła.

To było na opak.

Drogą część już masz. Nowoczesny GPU to dokładnie ten sprzęt, którego chce mały model językowy. Więc
zamiast kupować nowe pudełko: **pozwól temu, które masz, pracować, gdy go nie używasz**:

- Nikt przy klawiaturze? Obsługuje lokalną AI w twojej sieci.
- Siadasz do gry? Natychmiast schodzi na bok — GPU jest twoje, bez dyskusji.
- Przez chwilę nikt go nie potrzebuje? Wraca do snu, a twój licznik prądu przestaje zauważać, że
  istnieje.

To ten sam pomysł co wynajmowanie wolnego pokoju, gdy jesteś w pracy — tylko lokatorem jest model
językowy, nigdy nie zostawia okruszków na blacie i płaci ci w zaoszczędzonych abonamentach.

## Co to robi

- Uruchamia lokalny LLM na twoim własnym sprzęcie (przez [Strata](https://github.com/Niko1221/Strata)),
  dostępny dla dowolnego klienta zgodnego z OpenAI w twojej sieci lokalnej.
- Budzi komputer na żądanie pakietem Wake-on-LAN — przez resztę czasu pozostaje **wyłączony**.
- **Schodzi na bok w momencie, gdy człowiek się zaloguje.** Granie i obsługa AI nie dzielą GPU z
  gracją; ten wie, gdzie jego miejsce.
- **Wyłącza się sam, gdy jest bezczynny.** Żaden demon podgrzewający ci biuro o drugiej w nocy.
- **Nic nie opuszcza twojego domu.** Bez chmury, bez konta, bez klucza API, nikt nie liczy twoich
  tokenów.
- Instalacja wymaga `root` raz. Używanie — wybór modeli, sprawdzanie stanu, odinstalowanie — nie
  wymaga `root` wcale.

## Dzień z życia

```
08:12  Wlaczasz komputer i logujesz sie, by poczytac wiadomosci.  -> AI pozostaje wylaczone, GPU jest twoje
09:00  Wychodzisz do pracy.                                       -> komputer sam sie wylacza
14:30  Twoja druga maszyna potrzebuje odpowiedzi.                 -> wysyla magiczny pakiet; komputer
                                                                     budzi sie, laduje model, odpowiada
                                                                     i wraca do snu
21:04  Wracasz do domu i logujesz sie, by pograc.                 -> AI schodzi na bok w polowie zdania
21:05  Twoja gra zajmuje caly GPU.                                -> tak jak powinno byc
23:40  Wylaczasz wszystko na dzis.                                -> wszystko juz spi
```

## Szerszy obraz: obniżenie zużycia bazowego

Ciekawą liczbą w domu nie jest szczyt zużycia. Jest nią *baza* — waty, które płacisz o każdej
godzinie każdego dnia, niezależnie od tego, czy ktoś jest w domu.

Nowoczesne domy po cichu zapełniają się maszynami działającymi bez przerwy: NAS, host homelab, serwer
automatyki domowej. Coraz częściej jest to mały Proxmox, który i tak trzymasz włączony — a wiele z
nich działa na **Intel N100 lub podobnym**, w spoczynku około dziesięciu watów. Nocna lampka z
własnym zdaniem.

Postaw na tym pudełku agenta, a stanie się po cichu pożyteczne: jedna komenda uruchamia **Hermes
Agent** w kontenerze LXC (skrypt pomocniczy utrzymywany przez społeczność, poniżej), i masz
asystenta, który jest zawsze — w cenie żarówki.

To maleńkie pudełko nie uruchomi poważnego modelu i nie powinno próbować. Tu wkracza MOOCH: mały,
zawsze włączony agent **budzi komputer do gier tylko wtedy, gdy potrzebny jest prawdziwy model**,
odbiera odpowiedź, a duża maszyna natychmiast wraca do snu.

Dwie maszyny, każda robi to, w czym jest dobra:

- mała nigdy nie śpi i ledwo co zużywa;
- duża budzi się tylko do pracy.

Rezultat: dom, którego dolny poziom zużycia zostaje tam, gdzie go ustawiłeś — i GPU o mocy 400 watów,
który pracuje, gdy na to zasługuje, a nie dlatego, że zostawienie go włączonego było najwygodniejsze.

```bash
# Na twoim hoscie Proxmox — jedna komenda, skrypt utrzymywany przez spolecznosc:
bash -c "$(curl -fsSL https://raw.githubusercontent.com/community-scripts/ProxmoxVE/main/ct/hermesagent.sh)"
```

Następnie skieruj lokalny model tego agenta na MOOCH (zobacz przewodnik *Local Models* Hermes Agent).

- Dokumentacja Hermes Agent: <https://hermes-agent.nousresearch.com/docs>
- Skrypt Proxmox: <https://community-scripts.org/scripts/hermesagent>

## I część, której nikt nie powinien pomijać: prywatność

Lokalny model to nie tylko waty.

Agent taki jak Hermes trzyma twoje pliki, twoją pamięć, twój kalendarz, twoje dostępy, twój dom. Wie
o tobie bardzo dużo i powierza mu się bardzo dużo dostępu. Wysyłanie każdej z tych myśli do centrum
danych należącego do jednej z największych firm świata to, powiedzmy, *ciekawa* wymiana.

Uruchamianie modelu w domu trzyma myślenie w domu. Pamięć agenta zostaje na twoim dysku, pytania nigdy
nie opuszczają twojej sieci lokalnej, a w tle nie tyka żaden licznik. Twój komputer do gier może
pracuje na czarno — ale pracuje *dla ciebie*.

## Szybki start

Potrzebujesz maszyny z Linuksem, w miarę świeżym podmanem i zgodnym GPU (zobacz *Wymagania*). Na
świeżej maszynie:

```bash
curl -fsSL https://raw.githubusercontent.com/Y-Solo/mooch/main/install.sh | sudo bash
```

Albo, jeśli wolisz najpierw przeczytać, zanim uruchomisz (proszę, zrób tak):

```bash
git clone https://github.com/Y-Solo/mooch
cd mooch
less install.sh
sudo ./install.sh
```

Instalator wyjaśnia każdy krok po drodze, sprawdza twój sprzęt i — na końcu — wypisuje mały
**prompt, który możesz wkleić do Hermes Agent, którego sam hostujesz na swoim stale włączonym
mini-PC**, aby sam nauczył się rozmawiać z tą maszyną. Żadnych plików konfiguracyjnych do pisania
ręcznie.

Potem wybierz model. Dowolny. Bez roota, bez edycji, bez listy „zatwierdzonych" opcji:

```bash
mooch pull inkling-2-mini/SQ-10
```

To cały rytuał.

## Jak to działa (w skrócie)

```
   twoj mini-PC (Hermes Agent)  ──magiczny pakiet──▶  komputer do gier sie budzi
                               ──HTTP──────────────▶  lokalna AI odpowiada
                               ──cisza─────────────▶  …i wraca do snu
```

<p align="center"><img src="docs/assets/flow.svg" alt="On-demand cycle: asleep, waking, serving, back to sleep" width="100%"></p>

<p align="center"><img src="docs/assets/architecture.svg" alt="Architecture: two rootless containers sharing a control directory" width="100%"></p>

Dwa małe kontenery działają pod dedykowanym kontem bez uprawnień. AI żyje w pudełku bez dostępu do
twojego katalogu domowego i systemu; mały kontroler pilnuje twojego logowania i wyłącza AI w momencie,
w którym się logujesz. Odcięcie odbywa się przez zwykły plik, nie przez socket — najmniejsza możliwa
powierzchnia.

Jeśli chcesz szczegóły, wszystkie są w tym repozytorium: architektura, kontrakt API, model
bezpieczeństwa i uzasadnienie każdej decyzji.

## Wybór modeli

Celowo **nie ma katalogu do utrzymywania ani dołączonego modelu**. Bierz to, co udźwignie twój sprzęt
i twoja ciekawość:

```bash
mooch pull qwen/IQ3_XXS          # pobierz i przelacz
mooch pull inkling-2-mini/SQ-15
mooch current                    # co jest zaladowane
mooch ls                         # co pobrales
```

Modele pobierają się przy pierwszym starcie. Przełączenie działa bez restartu i bez roota.

## Ustawienia (bez roota, bez restartu)

Dwa pokrętła liczą się na co dzień, a oba mieszkają w zwykłym pliku, który możesz zmienić bez `sudo` —
zmiana jest stosowana w kilka sekund:

```bash
mooch config                 # pokaz aktualne ustawienia
mooch set idle 300           # wylacz po 5 minutach bezczynnosci (domyslnie: 60)
mooch set idle 0             # nigdy nie wylaczaj automatycznie
mooch set clients 192.168.1.20,127.0.0.1
```

Instalator pyta o ten czas podczas instalacji; zmień go później w dowolnym momencie przez
`mooch set idle <sekundy>`.

## Wymagania

- Linux z **podmanem ≥ 4.4** (rootless) — instalator mówi ci jasno, czego brakuje i dokładnie jak to
  naprawić.
- GPU, którego lokalny model może użyć (instalator sam wybierze odpowiedni wariant silnika).

> **Uczciwe zastrzeżenie.** To zostało zbudowane i przetestowane na **Fedora Atomic „Bluefin"** —
> niezmiennym systemie GNOME opartym na bootc. Jest *zaprojektowane* tak, by działać na innych
> dystrybucjach (rolling, LTS, niezmiennych), bo trzyma wszystko w kontenerach i poza `/usr`, ale to
> nie zostało udowodnione. Jeśli spróbujesz gdzie indziej, notatka o tym, jak poszło, byłaby naprawdę
> przydatna.

## Odinstalowanie

Nic tutaj nie jest zaprojektowane, by cię uwięzić:

```bash
sudo ./uninstall.sh         # albo, po instalacji:  mooch uninstall
```

Wszystko, co utworzył instalator, jest usuwane — konto, obrazy, modele, katalog współdzielony i
jedyna reguła systemowa. `KEEP_DATA=1 sudo ./uninstall.sh` zachowa pobrany model, jeśli planujesz
wrócić.

## Bezpieczeństwo w jednym zdaniu

Dostęp ma tylko twoja sieć lokalna, i to wyłącznie z adresów, które dopuścisz. AI działa w izolacji:
bez szyny systemowej, bez katalogu domowego, system plików tylko do odczytu. Jedna reguła polkit i
jeden helper to wszystkie zaangażowane uprawnienia. Szczegóły — i jak zweryfikować podpis wydania —
są w [SECURITY.md](SECURITY.md).

## Współpraca

Pomysły, zgłoszenia błędów i notatki typu „działa na mojej dystrybucji" są mile widziane — otwórz
issue i się przywitaj. Jeśli jesteś tu, bo też poczułeś lekki wyrzut sumienia, patrząc na dobry GPU,
który nic nie robi, jesteś wśród swoich.

## Licencja

MIT — zobacz [LICENSE](LICENSE). Weź, uruchom, zmień, rozpowszechniaj. Tylko nie obwiniaj nas, jeśli
twój rachunek za prąd nabierze osobowości.

---

*Polskie tłumaczenie [README.md](README.md). Reszta dokumentacji (`SECURITY.md`, `docs/`) jest po
angielsku.*
