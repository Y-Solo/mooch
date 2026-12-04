<p align="center"><img src="docs/assets/logo.svg" alt="MOOCH — Model On Otherwise-Chill Hardware" width="460"></p>

> 🌐 **English** · [Français](README.fr.md) · [Español](README.es.md) · [Deutsch](README.de.md) · [Português (BR)](README.pt-BR.md) · [Italiano](README.it.md) · [Nederlands](README.nl.md) · [Polski](README.pl.md)

# MOOCH

> Your gaming PC, quietly moonlighting as a local AI server.

<p align="center"><img src="docs/assets/hero.svg" alt="An always-on mini-PC wakes a sleeping gaming PC on demand" width="100%"></p>

---

## Why this exists

A gaming PC is a small miracle of engineering. It also spends most of its life at 3% load,
waiting for you to have free time.

Meanwhile, everyone is being sold an "AI PC" — a second, expensive machine that does *only*
inference — or a monthly subscription that rents you a slice of someone else's data centre and
quietly meters every token you type. Both cost money. The second one also costs electricity,
twice: once to run your idle gaming rig, and once to run the machine you bought because the
first one wasn't doing anything.

That felt backwards.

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

- Runs a local LLM on your own hardware (via [Strata](https://github.com/Niko1221/Strata)),
  reachable by any OpenAI-compatible client on your LAN.
- Wakes the PC on demand with a Wake-on-LAN packet — the PC stays **off** the rest of the time.
- **Gets out of the way the instant a human logs in.** Playing a game and serving an AI do not
  share a GPU gracefully; this one knows its place.
- **Powers itself off when idle.** No daemon quietly warming your office at 2 a.m.
- **Nothing leaves your home.** No cloud, no account, no API key, nobody counting your tokens.
- Installing needs `root` once. Using it — picking models, checking status, uninstalling — does
  not need `root` at all.

## A day in the life

```
08:12  You boot the PC and log in to check the news.  -> the AI stays off, the GPU is yours
09:00  You leave for work.                            -> the PC powers itself down
14:30  Your other machine needs an answer.            -> it sends a magic packet; the PC wakes,
                                                         loads the model, answers, goes quiet
21:04  You come home and log in to play.              -> the AI steps aside mid-sentence
21:05  Your game owns the whole GPU.                  -> as it should
23:40  You shut down for the day.                     -> everything is already asleep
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
part: the small, always-on agent **wakes the gaming PC only when a real model is needed**, gets
its answer, and the big machine goes straight back to sleep.

Two machines, each doing what it is good at:

- the small one never sleeps, and barely sips;
- the big one only wakes to work.

The result is a home whose power floor stays where you set it — and a 400-watt GPU that runs when
it earns its keep, not because leaving it on was the path of least resistance.

```bash
# On your Proxmox host — one command, community-maintained helper:
bash -c "$(curl -fsSL https://raw.githubusercontent.com/community-scripts/ProxmoxVE/main/ct/hermesagent.sh)"
```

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

Needs a Linux machine with a recent podman and a compatible GPU (see *Requirements*). On a fresh
machine:

```bash
curl -fsSL https://raw.githubusercontent.com/Y-Solo/mooch/main/install.sh | sudo bash
```

Or, if you prefer to read before you run (please do):

```bash
git clone https://github.com/Y-Solo/mooch
cd mooch
less install.sh
sudo ./install.sh
```

The installer explains each step as it goes, checks your hardware, and — at the end — prints a
small **prompt you can paste into the Hermes Agent you self-host on your always-on mini-PC**, so
it learns how to talk to this machine on its own. No configuration files to write by hand.

Then pick a model. Any model. No root, no editing, no list of "approved" choices:

```bash
mooch pull inkling-2-mini/SQ-10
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

If you want the details, they are all here in this repository: the architecture, the API
contract, the security model, and the reasoning behind each decision.

## Choosing models

There is deliberately **no catalogue to maintain and no model shipped**. Pick whatever your
hardware and your curiosity can carry:

```bash
mooch pull qwen/IQ3_XXS          # download and switch
mooch pull inkling-2-mini/SQ-15
mooch current                    # what is loaded
mooch ls                         # what you have pulled
```

Models download on first start. Switching takes effect without a reboot and without root.

## Settings (no root, no restart)

Two knobs matter day to day, and both live in a plain file you can change without `sudo` — the
change is picked up within seconds:

```bash
mooch config                 # show the current settings
mooch set idle 300           # power off after 5 minutes idle (default: 60)
mooch set idle 0             # never power off automatically
mooch set clients 192.168.1.20,127.0.0.1
```

The installer asks for this delay during install; change it any time afterwards with
`mooch set idle <seconds>`.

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
sudo ./uninstall.sh         # or, once installed:  mooch uninstall
```

Everything the installer created is removed — the account, the images, the models, the shared
directory and the single system rule. `KEEP_DATA=1 sudo ./uninstall.sh` keeps your downloaded
model if you plan to come back.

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
