<p align="center"><img src="docs/assets/logo.svg" alt="MOOCH — Model On Otherwise-Chill Hardware" width="460"></p>

> 🌐 **English** · [Français](README.fr.md) · [Español](README.es.md) · [Deutsch](README.de.md) · [Português (BR)](README.pt-BR.md) · [Italiano](README.it.md) · [Nederlands](README.nl.md) · [Polski](README.pl.md)

# MOOCH

> Your gaming PC, quietly moonlighting as a local AI server.

<p align="center"><img src="docs/assets/hero.svg" alt="An always-on mini-PC wakes a sleeping gaming PC on demand" width="100%"></p>

---

## Why this exists

A gaming PC is a small miracle of engineering. It also spends most of its life at 3% load,
waiting for you to have free time.

Meanwhile you are offered two expensive answers: buy an "AI PC" — a second machine that does
*only* inference — or rent, by subscription, a slice of someone else's data centre that meters
every token you type. Two extra bills, for capacity you need only now and then.

That is the wrong way round. The expensive machine is already sitting under your desk, switched
off.

You already own the expensive part. A modern GPU is exactly the hardware a small language model
wants. So instead of buying a new box, **let the box you have do the work while you are not
using it**:

- Nobody at the keyboard? It serves a local AI over your network.
- You sit down to play? It steps aside immediately — the GPU is yours, no arguments.
- Nobody needs it for a while? It goes back to sleep, and your electricity meter stops
  noticing it exists.

It is the same idea as renting out a spare room while you are at work, except the tenant is a
language model, it never leaves crumbs on the counter, and it pays you in saved subscriptions.

## What it does

- Runs a local LLM on your own hardware — via [Strata](https://github.com/Niko1221/Strata),
  [PolyStrata](https://github.com/simplexai-labs/PolyStrata) or
  [llama.cpp](https://github.com/ggml-org/llama.cpp), your choice — and speaks
  the **OpenAI API**, so the **Hermes Agent** on your always-on box can use it as its model — and so
  can any other client that lets you set a base URL.
- Wakes the PC on demand with a Wake-on-LAN packet — the PC stays **off** the rest of the time.
- **Gets out of the way the instant a human logs in.** Playing a game and serving an AI do not
  share a GPU gracefully; this one knows its place.
- **Powers itself off when idle.** If it was woken for a request and nobody logged in, it switches
  itself back off after a delay — no daemon quietly warming your office at 2 a.m.
- **Nothing leaves your home.** No cloud, no account, no API key, nobody counting your tokens.
- Installing needs `root` once. Using it — picking models, checking status, uninstalling — does
  not need `root` at all.

## A day in the life

```
08:12  You boot the PC and log in to check the news.  -> the AI stays off, the GPU is yours
09:00  You leave for work.                            -> you shut it down yourself; it only powers
                                                         itself off when nobody logged in
14:30  Your always-on mini-PC needs an answer.        -> it wakes the PC, which loads the model,
                                                         answers, then goes quiet again
21:04  You come home and log in to play.              -> the AI stops dead; the GPU is yours
22:40  You log out and head to bed.                   -> the AI quietly comes back, no reboot needed
```

## The bigger picture: shrink the baseline

The interesting number in a home is not the peak draw. It is the *baseline* — the watts you pay
for every hour of every day, whether anyone is home or not.

Modern homes are quietly filling up with always-on boxes: a NAS, a homelab host, a home
automation server. Increasingly that means one small Proxmox machine you already leave running —
and plenty of them run on an **Intel N100 or similar**, idling somewhere around ten watts. A
night light with opinions.

Put an agent on that box and it gets quietly useful: one command spins up a **Hermes Agent**
LXC (community-maintained helper below), and now you have an assistant that is always there, for
the price of a lightbulb.

That tiny box cannot run a serious model, and it should not try. This is where MOOCH does its
part: the agent asks for its local model, gets no answer, and a small piece of MOOCH on the
always-on box wakes the gaming PC with a magic packet. The request goes through, the answer comes
back, and the big machine goes straight back to sleep.

Two machines, each doing what it is good at:

- the small one never sleeps, and barely sips;
- the big one only wakes to work.

The result is a home whose power floor stays where you set it — and a 400-watt GPU that runs when
it earns its keep, not because leaving it on was the path of least resistance.

```bash
# On your Proxmox host:
bash -c "$(curl -fsSL https://raw.githubusercontent.com/community-scripts/ProxmoxVE/main/ct/hermesagent.sh)"
```

That is the community helper from [community-scripts.org](https://community-scripts.org/scripts/hermesagent):
one command, and it spins up a small unprivileged **Debian 13** LXC on Proxmox VE with Hermes Agent
inside. It belongs to that project, not to MOOCH, and the command follows its `main` branch — see its
page for the version and resources you will actually get.

Then point that agent's local model at MOOCH (see Hermes Agent's *Local Models* guide).

- Hermes Agent docs: <https://hermes-agent.nousresearch.com/docs>
- Proxmox helper script: <https://community-scripts.org/scripts/hermesagent>

## And the part nobody should skip: privacy

A local model is not only about watts.

An agent like Hermes holds your files, your memory, your calendar, your logins, your home. It
knows a great deal about you, and it is trusted with a great deal of access. Sending every one of
those thoughts to a data centre owned by one of the largest companies on Earth is, let us say, an
interesting trade.

Running the model at home keeps the thinking at home. The agent's memory stays on your disk, the
questions never leave your LAN, and there is no meter ticking in the background. Your gaming PC
may be moonlighting — but it is moonlighting *for you*.

## Quick start

Needs a Linux machine with a recent podman and a compatible GPU. It has only been tested on
**Fedora Atomic "Bluefin"** — see *Requirements* for the honest version of that claim. On a fresh
machine:

```bash
d=$(mktemp -d) && curl -fsSL https://github.com/Y-Solo/mooch/releases/latest/download/mooch.tar.gz | tar xz -C "$d" && sudo "$d/mooch/install.sh"
```

That fetches the latest **release** — a sealed snapshot, not a branch, so what you get cannot change under you. You can check it before running it: see *Supply chain* in [SECURITY.md](SECURITY.md).

Or take the slow road — read the code, then run it from the checkout:

```bash
git clone https://github.com/Y-Solo/mooch
cd mooch
less install.sh
sudo ./install.sh
```

If something looks wrong afterwards, `sudo ./diag.sh` (in the checkout) walks the whole installation and says, in plain words, what it found.

The installer explains each step as it goes, checks your hardware, and — at the end — prints a
small **prompt you can paste into the Hermes Agent you self-host on your always-on mini-PC**, so
it learns how to talk to this machine on its own. No configuration files to write by hand.

> **The one honest catch.** That last step is done *by the agent itself*, so the agent has to be up
> and thinking — which means it still needs a cloud model at that moment, because there is no local
> one yet. That is the small compromise in the design: a cloud model once, to introduce the local
> one. It was tested with **DeepSeek Flash**; ChatGPT, Gemini or Claude should work just as well.
> Once MOOCH is running, switch the agent over and it stays on your hardware.

Then add a model to your library, **on the gaming PC** — any model, with no root and nothing to edit:

```bash
mooch pull inkling-2-mini/SQ-10        # run this ON the gaming PC
```

That is the whole ritual.

## How it works (the short version)

```
   your mini-PC (Hermes Agent)  ──magic packet──▶  the gaming PC wakes up
                                ──HTTP──────────▶  a local AI answers
                                ──silence───────▶  …and it goes back to sleep
```

<p align="center"><img src="docs/assets/flow.svg" alt="On-demand cycle: asleep, waking, serving, back to sleep" width="100%"></p>

<p align="center"><img src="docs/assets/architecture.svg" alt="Architecture: two rootless containers sharing a control directory" width="100%"></p>

Two small containers run under a dedicated, unprivileged account. The AI lives in a box with no
access to your home or your system; a tiny controller watches for you logging in and shuts the
AI down the moment you do. Cutting the AI uses a plain file, not a socket — the smallest possible
surface.

**Talking to it.** The API is the OpenAI one — `POST /v1/chat/completions`, `POST /v1/responses`,
`GET /v1/models`, streaming included — plus Anthropic's `POST /v1/messages`. Any client where you can
set a base URL will work; the model name is yours to pick, and the key is the one you configured (or
anything at all, if you set none). It is *not* a full OpenAI replacement: no embeddings, no image
generation, no audio. And the client's address has to be in the allowlist, like everything else.

If you want the details, they are all here in this repository: the security model
([SECURITY.md](SECURITY.md)), the compatibility notes ([docs/COMPAT.md](docs/COMPAT.md)), the design
reasoning ([PUBLISHING.md](PUBLISHING.md)) and the installer itself, which explains each step.

## Adding models

Take whatever your hardware and your curiosity can carry:

```bash
mooch pull qwen/IQ3_XXS        # download and switch
mooch pull inkling-2-mini/SQ-15
mooch current                  # what is loaded
mooch ls                       # what is stored on disk, with sizes
mooch rm inkling-2-mini-SQ-15  # delete one (asks first)
```

Run them on the gaming PC: it is the machine that holds the models. They download on first start, and switching takes effect without a reboot. Listing and deleting work with no `root` either.

## Engines

The model runs in a container, and MOOCH does not care which engine is inside it. Three ship:

| Engine | What it is | Image |
|---|---|---|
| **strata** | Strata's own packs — the tested path | prebuilt, pinned |
| **polystrata** | the Strata fork with its own engine (GGUF, more models) | built on your machine from a pinned ref |
| **llamacpp** | llama.cpp's server, any GGUF from Hugging Face | prebuilt, digest-pinned |

An engine is a **file**: `engines/<name>.conf`. It says where the image comes from and how to start
it — nothing about engines is coded into MOOCH, so adding one (Ollama, say) is dropping a file.

The installer **asks** which engine the always-on session should run, and you can see or change the
preference later:

```bash
sudo ./install.sh --engine polystrata     # answer it up front instead (unattended installs); default: strata
mooch engines                             # what is installed, and what each one is
mooch set engine llamacpp                 # the preference (apply it with: mooch restart)
```

`polystrata` has no prebuilt image, so the installer builds it on your machine from the upstream
source. It follows the **newest release** by default (`BUILD_REF=latest`): the installer resolves
that to a concrete tag *before it builds anything*, prints it, and records it — `mooch engines`
shows the version you have and tells you when a newer one exists. Pin an exact tag in
`engines/polystrata.conf` (or pass `--engine-ref <tag>`) when you want a reproducible install.

And compare them **in your own session**, on the GPU, with no root — one after another, with any
setting you like:

```bash
mooch try --engine strata    inkling-2-mini/SQ-10
mooch try --engine llamacpp  ggml-org/Qwen3-0.6B-GGUF:Q8_0
mooch try --engine llamacpp --env LLAMA_ARG_CTX_SIZE=8192 --env LLAMA_ARG_N_GPU_LAYERS=99  <repo>:Q8_0
mooch try --stop
```

Every engine keeps its models in **one shared volume** (`/var/lib/mooch/data`), so there is a single
`mooch ls` and a single `mooch rm`. Engines that read **GGUF** also share one folder
(`/var/lib/mooch/data/gguf`): a `.gguf` placed there is visible to all of them.

### When a download crawls

A single connection to a distant CDN is often capped — sometimes brutally. Measured here on one
bad route: **34 KB/s from one stream, 57 MB/s from six**, same file, same minute. `mooch fetch`
downloads a `.gguf` **in parallel** into the shared folder, so the engine then loads a local file,
with no network at load time:

```bash
mooch fetch Qwen/Qwen2.5-0.5B-Instruct-GGUF:Q8_0     # 6 connections by default
mooch fetch ggml-org/models:stories15M --parts 12    # ask for more
mooch try --engine llamacpp file:qwen2.5-0.5b-instruct-q8_0.gguf
```

The size is checked before the file is kept, and one copy serves every GGUF engine.

## Trying a model in your own session

`mooch try` runs the *active* engine (Strata by default — see *Engines*) in your own session, on the same model store and with the same
settings — so you can benchmark a model, or tune one, while you are at the keyboard, and the LLM
session will then serve exactly what you settled on:

```bash
mooch try inkling-2-mini/SQ-10   # start it in your session (GPU); prints the endpoint and the key
mooch try --stop                 # stop it
```

It is an ordinary rootless container, run as a small **systemd user service bound to your graphical
session**: the endpoint is `http://127.0.0.1:8090/v1` (OpenAI-compatible) and it is **stopped
automatically when you log out**, handing the GPU straight back to the LLM session — which resumes
on its own, no reboot. It holds the GPU while it runs, so do not run it beside the LLM session
(which is paused while you are logged in anyway). The first run pulls the Strata image into your own
storage (~1.3 GB) and downloads the model if it is not in the library yet.

> **One-time finish.** `mooch try` reaches the shared store through the `mooch` group, and that
> group has to be present in your *systemd session* — which only happens after a full re-login.
> So, once after installing: log out and back in (or reboot). A plain `newgrp` is not enough for
> the service. If the group is missing, `mooch try` says so plainly instead of failing quietly.

## Settings (no root, no restart)

Two knobs matter day to day, and both live in a plain file you can change without `sudo` — the
change is picked up within seconds:

```bash
mooch config                 # show the current settings
mooch set idle 300           # power off after 5 minutes idle (default: 60)
mooch set idle 0             # never power off automatically
mooch set clients 192.168.1.20,127.0.0.1
mooch status                 # is it up, and what the remote agent can ask for
mooch logs                   # follow the LLM + controller log
```

The installer asks for this delay during install; change it any time afterwards with
`mooch set idle <seconds>`.

### Extra engine settings

Anything the engine itself takes — a KV format, a drafter, a long-context mode — goes in one more
plain file, with no root, and it applies in seconds:

```bash
mooch args                                        # what the engine receives, plus your extras
mooch arg KV=k8v4                                 # one setting, under the engine's own name
mooch arg 'STRATA_SET=kv-resident=32768 basinkv=1'
mooch arg -KV                                     # remove one
```

The names are the engine's, so the file is engine-specific: `STRATA_SET` (the catch-all,
space-separated `KEY=VALUE`, exactly as `strata launch --set` takes them — lowercase names are engine
flags, `ALL_CAPS` names are environment variables), `KV`, `DRAFTING`, `DRAFT_VOCAB` and `PARALLEL` for
Strata and PolyStrata; `LLAMA_ARG_*` for llama.cpp. Your lines win over the descriptor's tuning, the
model itself still comes from `mooch pull`, the engine restarts a few seconds after the file changes,
and `mooch try` uses the same settings — so what you measure in your session is what the background
session will run.

Two traps worth knowing, both in `STRATA_SET`: a key you **remove** stays in the engine's saved preset
in the data volume, so delete-and-reload is not enough — switch it **off** instead
(`mooch arg STRATA_SET=basinkv=off`); and booleans are `1`, never `on`/`true`/`yes`, which become a bare
flag and swallow the option that follows.

A worked example, PolyStrata on a 12 GB card: keep the context streamed and give the rest of the
VRAM to the expert cache.

```bash
mooch arg KV=k8v4
mooch arg DRAFTING=dflash2
mooch arg 'STRATA_SET=kv-resident=32768 vram-reserve-mib=512 draft-conf=0.8 spec=4'
```

## Requirements

- Linux with **podman ≥ 4.4** (rootless) — the installer tells you, in plain words, if something
  is missing and exactly how to fix it.
- A GPU the local model can use (the installer picks the right engine flavour for you).

> **Honest disclaimer.** This has been built and tested on **Fedora Atomic "Bluefin"** — an
> immutable, bootc-based GNOME system. It is *designed* to work on other distributions (rolling,
> LTS, immutable) because it keeps everything in containers and out of `/usr`, but those are
> unproven. If you try it elsewhere, a note on how it went would be genuinely useful.

## Uninstalling

Nothing here is designed to trap you:

```bash
mooch uninstall
```

Everything the installer created is removed — the account, the images, the models, the shared
directory and the two system files. If you plan to come back, the uninstaller in the checkout
(`KEEP_DATA=1 sudo ./uninstall.sh`) backs your model up first.

## Security in one breath

Only your LAN can reach it, only from the addresses you allowlist. The AI runs isolated: no
system bus, no home, read-only filesystem. One polkit rule and one helper are all the privileges
involved. The details — and how to verify a release signature — are in [SECURITY.md](SECURITY.md).

## Contributing

Ideas, bug reports and "it worked on my distro" notes are all welcome — open an issue and say
hello. If you are here because you, too, felt a little guilty watching a good GPU idle, you are
among friends.

## License

MIT — see [LICENSE](LICENSE). Take it, run it, change it, ship it. Just do not blame us if your
electricity bill develops a personality.
