<p align="center"><img src="docs/assets/logo.svg" alt="MOOCH — Model On Otherwise-Chill Hardware" width="460"></p>

> 🌐 [English](README.md) · [Français](README.fr.md) · [Español](README.es.md) · [Deutsch](README.de.md) · [Português (BR)](README.pt-BR.md) · [Italiano](README.it.md) · [Nederlands](README.nl.md) · **Polski**

# MOOCH

> Twój komputer do gier, który po cichu pracuje jako lokalny serwer AI.

<p align="center"><img src="docs/assets/hero.svg" alt="An always-on mini-PC wakes a sleeping gaming PC on demand" width="100%"></p>

---

## Dlaczego to istnieje

Komputer do gier to mały cud inżynierii. Spędza też większość życia przy 3 % obciążenia, czekając, aż
w końcu będziesz mieć wolny czas.

W międzyczasie proponuje się ci dwie drogie odpowiedzi: kupno „komputera AI" — drugiej, drogiej
maszyny, która robi *wyłącznie* wnioskowanie — albo wynajem w abonamencie kawałka cudzego centrum
danych, który liczy każdy token, który wpiszesz. Dwie dodatkowe faktury za moc, której potrzebujesz
tylko od czasu do czasu.

To odwrotnie, niż być powinno. Drogą maszynę masz już pod biurkiem — wyłączoną.

Drogą część już masz. Nowoczesny GPU to dokładnie ten sprzęt, którego chce mały model językowy. Więc
zamiast kupować nowe pudełko: **pozwól temu, które masz, pracować, gdy go nie używasz**:

- Nikt przy klawiaturze? Obsługuje lokalną AI w twojej sieci.
- Siadasz do gry? Natychmiast schodzi na bok — GPU jest twoje, bez dyskusji.
- Przez chwilę nikt go nie potrzebuje? Wraca do snu, a twój licznik prądu przestaje zauważać, że
  istnieje.

To ten sam pomysł co wynajmowanie wolnego pokoju, gdy jesteś w pracy — tylko lokatorem jest model
językowy, nigdy nie zostawia okruszków na blacie i płaci ci w zaoszczędzonych abonamentach.

## Co to robi

- Uruchamia lokalny LLM na twoim własnym sprzęcie — przez [Strata](https://github.com/Niko1221/Strata),
  [PolyStrata](https://github.com/simplexai-labs/PolyStrata) lub
  [llama.cpp](https://github.com/ggml-org/llama.cpp), twój wybór — i mówi **API OpenAI**: korzysta
  z niego **Hermes Agent** na twojej stale włączonej maszynie — a także każdy inny klient, w którym
  możesz ustawić adres bazowy.
- Budzi komputer na żądanie pakietem Wake-on-LAN — przez resztę czasu pozostaje **wyłączony**.
- **Schodzi na bok w momencie, gdy człowiek się zaloguje.** Granie i obsługa AI nie dzielą GPU z
  gracją; ten wie, gdzie jego miejsce.
- **Wyłącza się sam, gdy jest bezczynny.** Jeśli został obudzony do obsługi żądania i nikt się nie
  zalogował, po pewnym czasie sam się wyłącza — żaden demon po cichu nie podgrzewa ci biura o drugiej
  w nocy.
- **Nic nie opuszcza twojego domu.** Bez chmury, bez konta, bez klucza API, nikt nie liczy twoich
  tokenów.
- Instalacja wymaga `root` raz. Używanie — wybór modeli, sprawdzanie stanu, odinstalowanie — nie
  wymaga `root` wcale.

## Dzień z życia

```
08:12  Wlaczasz komputer i logujesz sie, by poczytac wiadomosci.  -> AI pozostaje wylaczone, GPU jest twoje
09:00  Wychodzisz do pracy.                                       -> wylaczasz go sam; sam wylaczy sie tylko,
                                                                     gdy nikt sie nie zalogowal
14:30  Twoj mini-PC (zawsze wlaczony) potrzebuje odpowiedzi.      -> budzi komputer, ktory laduje model,
                                                                     odpowiada i wraca do snu
21:04  Wracasz do domu i logujesz sie, by pograc.                 -> AI zatrzymuje sie natychmiast; GPU jest twoje
22:40  Wylogowujesz sie i idziesz spac.                           -> AI po cichu wraca, bez restartu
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

To maleńkie pudełko nie uruchomi poważnego modelu i nie powinno próbować. Tu wkracza MOOCH: agent
prosi o swój lokalny model, nie dostaje odpowiedzi, a mały kawałek MOOCH na zawsze włączonej maszynie
budzi komputer do gier magicznym pakietem. Żądanie przechodzi, odpowiedź wraca, a duża maszyna
natychmiast wraca do snu.

Dwie maszyny, każda robi to, w czym jest dobra:

- mała nigdy nie śpi i ledwo co zużywa;
- duża budzi się tylko do pracy.

Rezultat: dom, którego dolny poziom zużycia zostaje tam, gdzie go ustawiłeś — i GPU o mocy 400 watów,
który pracuje, gdy na to zasługuje, a nie dlatego, że zostawienie go włączonego było najwygodniejsze.

```bash
# Na twoim hoście Proxmox:
bash -c "$(curl -fsSL https://raw.githubusercontent.com/community-scripts/ProxmoxVE/main/ct/hermesagent.sh)"
```

To skrypt pomocniczy od społeczności z [community-scripts.org](https://community-scripts.org/scripts/hermesagent):
jedna komenda, a uruchamia mały, nieuprzywilejowany kontener **Debian 13** LXC na Proxmox VE z Hermes
Agent w środku. Należy do tamtego projektu, nie do MOOCH, a komenda podąża za jego gałęzią `main` —
zajrzyj na jego stronę, by poznać wersję i zasoby, które faktycznie dostaniesz.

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

Potrzebujesz maszyny z Linuksem, w miarę świeżym podmanem i zgodnym GPU. Zostało to przetestowane
tylko na **Fedora Atomic „Bluefin"** — zobacz *Wymagania*, by poznać uczciwą wersję tego twierdzenia.
Na świeżej maszynie:

```bash
d=$(mktemp -d) && curl -fsSL https://github.com/Y-Solo/mooch/releases/latest/download/mooch.tar.gz | tar xz -C "$d" && sudo "$d/mooch/install.sh"
```

To pobiera najnowsze **wydanie** — zapieczętowaną migawkę, nie gałąź, więc to, co dostajesz, nie zmieni się pod tobą. Możesz to sprawdzić przed uruchomieniem: zobacz *Łańcuch dostaw* w [SECURITY.md](SECURITY.md).

Albo wybierz dłuższą drogę — przeczytaj kod, a potem uruchom go z repozytorium:

```bash
git clone https://github.com/Y-Solo/mooch
cd mooch
less install.sh
sudo ./install.sh
```

Jeśli później coś nie działa, `sudo ./diag.sh` (w repozytorium) przechodzi całą instalację i mówi prostymi słowami, co znalazł.

Instalator wyjaśnia każdy krok po drodze, sprawdza twój sprzęt i — na końcu — wypisuje mały
**prompt, który możesz wkleić do Hermes Agent, którego sam hostujesz na swoim stale włączonym
mini-PC**, aby sam nauczył się rozmawiać z tą maszyną. Żadnych plików konfiguracyjnych do pisania
ręcznie.

> **Jedyny prawdziwy haczyk.** Ten ostatni krok wykonuje *sam agent*, więc w tym momencie agent musi
> działać i myśleć — a to oznacza, że wciąż potrzebuje modelu w chmurze, bo lokalnego jeszcze nie ma.
> To ten mały kompromis w projekcie: model w chmurze raz, by przedstawić lokalny. Przetestowano to z
> **DeepSeek Flash**; ChatGPT, Gemini albo Claude powinny działać równie dobrze. Gdy MOOCH już działa,
> przełącz agenta i zostaje na twoim sprzęcie.

Następnie dodaj model do swojej biblioteki, **na komputerze do gier** — dowolny, bez roota i bez niczego do edycji:

```bash
mooch pull inkling-2-mini/SQ-10        # uruchom NA komputerze do gier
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

**Jak się z nim rozmawia.** API jest to API OpenAI — `POST /v1/chat/completions`, `POST /v1/responses`,
`GET /v1/models`, ze streamingiem włącznie — plus Anthropic `POST /v1/messages`. Każdy klient, w którym
możesz ustawić adres bazowy, zadziała; nazwa modelu jest do wyboru, a klucz to ten, który
skonfigurowałeś (albo cokolwiek, jeśli nie ustawiłeś żadnego). To jednak *nie* jest pełny zamiennik
OpenAI: żadnych embeddings, żadnego generowania obrazów, żadnego audio. A adres klienta musi być na
liście dozwolonych, jak wszystko inne.

Jeśli chcesz szczegóły, wszystkie są w tym repozytorium: model bezpieczeństwa
([SECURITY.md](SECURITY.md)), notatki o kompatybilności ([docs/COMPAT.md](docs/COMPAT.md)),
uzasadnienie projektu ([PUBLISHING.md](PUBLISHING.md)) i sam instalator, który wyjaśnia każdy krok.

## Dodawanie modeli

Bierz to, co udźwignie twój sprzęt i twoja ciekawość:

```bash
mooch pull qwen/IQ3_XXS        # pobierz i przełącz
mooch pull inkling-2-mini/SQ-15
mooch current                  # co jest załadowane
mooch ls                       # co jest na dysku, z rozmiarami
mooch rm inkling-2-mini-SQ-15  # usuń (pyta o potwierdzenie)
```

Uruchom je na komputerze do gier: to maszyna, która trzyma modele. Pobierają się przy pierwszym starcie, a przełączenie działa bez restartu. Wylistowanie i usuwanie też nie wymagają `root`.

## Silniki

Model działa w kontenerze, a MOOCH nie dba o to, jaki silnik ma w środku. Dostępne są trzy:

| Silnik | Co to jest | Obraz |
|---|---|---|
| **strata** | własne paczki Strata — przetestowana ścieżka | gotowy, przypięty |
| **polystrata** | fork Strata z własnym silnikiem (GGUF, więcej modeli) | budowany na twojej maszynie z przypiętego refa |
| **llamacpp** | serwer llama.cpp, dowolny GGUF z Hugging Face | gotowy, przypięty do digestu |

Silnik to **plik**: `engines/<name>.conf`. Mówi, skąd pochodzi obraz i jak go uruchomić — nic
związanego z silnikami nie jest zakodowane w MOOCH, więc dodanie kolejnego (powiedzmy Ollama) to
wrzucenie pliku.

Wybierz ten, który uruchamia stale włączona sesja, już podczas instalacji, a później zobacz lub
zmień preferencję:

```bash
sudo ./install.sh --engine polystrata     # domyślnie: strata
mooch engines                             # co jest zainstalowane, i czym jest każdy z nich
mooch set engine llamacpp                 # preferencja (zastosuj ją przez: mooch restart)
```

I porównaj je **we własnej sesji**, na GPU, bez roota — jeden po drugim, z dowolnym ustawieniem,
jakie chcesz:

```bash
mooch try --engine strata    inkling-2-mini/SQ-10
mooch try --engine llamacpp  ggml-org/Qwen3-0.6B-GGUF:Q8_0
mooch try --engine llamacpp --env LLAMA_ARG_CTX_SIZE=8192 --env LLAMA_ARG_N_GPU_LAYERS=99  <repo>:Q8_0
mooch try --stop
```

Każdy silnik trzyma swoje modele w **jednym współdzielonym wolumenie** (`/var/lib/mooch/data`), więc
jest jedno `mooch ls` i jedno `mooch rm`. Silniki, które czytają **GGUF**, dzielą też jeden folder
(`/var/lib/mooch/data/gguf`): plik `.gguf` umieszczony tam jest widoczny dla wszystkich.

## Wypróbowanie modelu we własnej sesji

`mooch try` uruchamia *aktywny* silnik w twojej sesji (domyślnie Strata — zobacz sekcję Silniki), na
tym samym magazynie modeli i z tymi samymi ustawieniami — dzięki temu możesz zrobić benchmark modelu
albo go dostroić, siedząc przy klawiaturze, a sesja LLM będzie potem serwować dokładnie to, na czym
się zatrzymałeś:

```bash
mooch try inkling-2-mini/SQ-10   # uruchom w swojej sesji (GPU); wypisze endpoint i klucz
mooch try --stop                 # zatrzymaj
```

To zwykły kontener bez uprawnień, uruchamiany jako mała **usługa użytkownika systemd przypisana do twojej
sesji graficznej**: endpoint to `http://127.0.0.1:8090/v1` (zgodny z OpenAI), a jest **zatrzymywany
automatycznie, gdy się wylogujesz**, oddając GPU od razu sesji LLM — która wznawia działanie sama, bez
restartu. Trzyma GPU, dopóki działa, więc nie uruchamiaj go obok sesji LLM (która i tak jest wstrzymana,
gdy jesteś zalogowany). Pierwsze uruchomienie ściąga obraz Strata do twojej własnej pamięci (~1,3 GB) i
pobiera model, jeśli jeszcze nie ma go w bibliotece.

> **Jednorazowe dokończenie.** `mooch try` sięga do współdzielonego magazynu przez grupę `mooch`, a ta
> grupa musi być obecna w twojej *sesji systemd* — co następuje dopiero po pełnym ponownym zalogowaniu.
> Więc raz po instalacji: wyloguj się i zaloguj ponownie (albo zrestartuj). Samo `newgrp` nie wystarczy
> dla tej usługi. Jeśli grupy brakuje, `mooch try` powie o tym wprost, zamiast po cichu zawieść.

## Ustawienia (bez roota, bez restartu)

Dwa pokrętła liczą się na co dzień, a oba mieszkają w zwykłym pliku, który możesz zmienić bez `sudo` —
zmiana jest stosowana w kilka sekund:

```bash
mooch config                 # pokaz aktualne ustawienia
mooch set idle 300           # wylacz po 5 minutach bezczynnosci (domyslnie: 60)
mooch set idle 0             # nigdy nie wylaczaj automatycznie
mooch set clients 192.168.1.20,127.0.0.1
mooch status                 # czy działa, i o co może prosić zdalny agent
mooch logs                   # śledzić dziennik LLM + kontrolera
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
mooch uninstall
```

Wszystko, co utworzył instalator, jest usuwane — konto, obrazy, modele, katalog współdzielony i
dwa pliki systemowe. `KEEP_DATA=1 sudo ./uninstall.sh` zachowa pobrany model, jeśli planujesz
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
