# LLM headless

Run a local LLM (via [Strata](https://github.com/Niko1221/Strata)) on a gaming PC
**on demand**: wake it over the network, serve OpenAI-compatible requests, cut the LLM the
moment a human logs in, and power the machine off when idle.

- **Zero handshake** — a client only (1) wakes the PC (Wake-on-LAN) and (2) calls the API.
  The PC never calls back.
- **Rootless containers** — two Quadlet units run under a dedicated `llm` service account.
- **Isolated LLM** — the model container has no system bus, no home, a read-only root, and
  listens only on `127.0.0.1`.
- **Models with no root** — pick any Strata model (Ollama-style); the human user never needs
  `sudo` to choose or download one.
- **Minimal root** — one account, one group, two Quadlet files, one shared directory, one
  polkit rule and one privileged helper. Nothing in `/usr` except the helper; nothing in
  `/etc` except the polkit rule.

> **Tested target.** Development and testing focus on **Fedora Atomic "Bluefin"** — now a
> **bootc**-based immutable image (GNOME/Wayland). Other distributions (rolling, LTS, immutable)
> are **expected** to work — the design keeps everything in containers and out of `/usr` — but
> they are **not validated**. Please report results on other distros.

---

## 1. Principle

| Step | Who | What |
|---|---|---|
| Wake | client | WoL magic packet (no dialogue with the PC) |
| Boot | PC | normal boot → **GDM login screen** (no autologin) |
| LLM ready | `llm` container | Strata loaded, API on `127.0.0.1:8080` |
| Use | client | calls `http://<pc>:8081/v1/...` (IP allowlist + optional token) |
| Human logs in | `llm-controller` | detects the login → **cuts the LLM** (GPU back to the desktop) |
| Idle | `llm-controller` | after `IDLE_TIMEOUT` s with no human and no request → **power off** |

---

## 2. Architecture (two containers + a shared control dir)

```
                 LAN
                  │  :8081  (IP allowlist + optional token)
                  ▼
        ┌──────────────────────────────────────────┐
        │ llm-controller   (Network=host)           │
        │  • API entry → relays to 127.0.0.1:8080    │
        │  • GET /models, POST /models/select        │
        │  • reads logind (SYSTEM bus)              │  ← only container with the bus
        │  • human login → writes /ctrl/stop         │
        │  • idle → powers off                      │
        └───────────────┬──────────────────────────┘
                        │ /var/lib/llm-headless  (shared, group llm-headless)
                        │   stop, models.conf, known.list
                        ▼
        ┌──────────────────────────────────────────┐
        │ llm   (ISOLATED container)                 │
        │  • Strata + GPU (CDI)                      │  ← NO system bus
        │  • exposed only on 127.0.0.1:8080          │
        │  • reads /ctrl/models.conf (read-only)     │
        └──────────────────────────────────────────┘
```

- **`llm`** sees neither your home, nor the system bus, nor the LAN. Its only writable volume
  is the model volume (`/data`); the shared dir is mounted read-only.
- **`llm-controller`** is the only container that touches the system bus. The LLM is cut
  through **no podman socket at all** — just a flag file.

---

## 3. Files

```
llm-headless/
├── LICENSE  README.md  version
├── install.sh                          # ROOT (once)
├── uninstall.sh                        # ROOT
├── config/
│   ├── llm.env                         # ports, allowlist, token, idle…
│   └── models.conf                     # the active model (copied to the shared dir)
├── quadlet/                            # llm.container, llm-controller.container
├── controller/                         # controller image (Fedora + python3) + code
├── llm/                                # LLM image (Strata + supervisor)
├── cli/
│   ├── llm-models                      # model CLI, NO root (Ollama-style)
│   └── llm-headless                    # status helper, NO root
├── admin/llm-headless-admin            # the ONLY privileged helper (pkexec/sudo)
├── gui/
│   ├── llm-headless.desktop            # applications-menu entry
│   └── llm-headless-panel              # zenity panel: Status / Models / Restart / Uninstall
└── polkit/50-llm-headless.rules        # the ONE privileged-grant file
```

---

## 4. Install

One-liner (fresh machine):

```bash
curl -fsSL https://raw.githubusercontent.com/Y-Solo/llm-headless/main/install.sh | sudo bash
```

Or from a checkout (recommended — you can read it first):

```bash
git clone https://github.com/Y-Solo/llm-headless
cd llm-headless && less install.sh && sudo ./install.sh
```

The installer detects your distro and GPU, checks prerequisites, creates the `llm` account, the
`llm-headless` group and the shared directory, deploys the config and Quadlets, builds the two
images, installs the privileged helper, and starts the services. At the end it prints a
**ready-to-paste prompt** for your *other* Hermes (or any OpenAI-compatible client).

Then pick a model — **no root**:

```bash
llm-models pull inkling-2-mini/SQ-10
```

> After the first install, log out and back in (or run `newgrp llm-headless`) so your shell picks
> up the new group membership — that is what lets you manage models without `sudo`.

Verify:

```bash
llm-headless status                                   # controller + models
systemctl --user -M llm@ status llm.service llm-controller.service
journalctl --user -M llm@ -u llm-controller -f
```

---

## 5. Managing models (no root)

`llm-models` is Ollama-style and **does not validate against a fixed list** — pull whatever
Strata supports; it downloads on first start.

```bash
llm-models pull qwen/IQ3_XXS          # download + switch
llm-models pull inkling-2-mini/SQ-15
llm-models current                    # show the active model
llm-models ls                         # list the models you have pulled
```

Behind the scenes the selection is just the group-writable `/var/lib/llm-headless/models.conf`;
the LLM supervisor notices the change and restarts Strata within a few seconds. **No sudo,
ever.** (You can also edit that file by hand.)

A **GUI** is installed in your applications menu (**LLM headless**): Status, Models (choose /
download), Restart, and **Uninstall** (via `pkexec`, with a normal password prompt).

---

## 6. Configuration

**`/home/llm/.config/llm-headless/llm.env`** (root-owned, `0600`):

| Key | Role |
|---|---|
| `PROXY_PORT` | API entry on the LAN (default `8081`) |
| `ALLOWED_CLIENTS` | IPs allowed on the API entry |
| `CLIENT_API_KEY` | expected Bearer token (empty = allowlist only) |
| `IDLE_TIMEOUT` | seconds without request **and** without a human → power off |
| `NON_HUMAN_USERS` | sessions ignored (`llm`, `gdm`, `gdm-greeter`) |
| `API_KEY` | internal Strata key |

**`/var/lib/llm-headless/models.conf`** (group-writable, no root): `FAMILY`, `MODEL`,
`CONTEXT`, `KV`, `VISION`.

### API contract

- `GET :8081/health` → `200 "ok"` (controller up). **Does not** rearm the idle timer.
- `GET :8081/models` → `{"object":"list","active":{...},"known":[...],"state":"free|busy"}`.
- `POST :8081/models/select` — body `{"family":"qwen","model":"IQ3_XXS"}` — switches the model.
- Any other `:8081/...` → relayed to the LLM (OpenAI-compatible). **Rearms** the idle timer.
- Header **`X-LLM-State`** on every response:
  - `free` → nobody logged in: the LLM is loading **or** answering (check `/v1/models`).
  - `busy` → a human is on the PC: the LLM is cut **for good** this boot.

So: `200 /v1/models` = ready; `503` + `busy` = occupied (give up); `503` + `free` = **loading**
(retry until timeout).

---

## 7. Minimizing root — summary

- **Account** `llm` (`useradd -m`) and group **`llm-headless`** (the human user is added to it).
- **`loginctl enable-linger llm`**.
- **Two Quadlets** copied into `~llm/.config/containers/systemd/`.
- **Shared dir** `/var/lib/llm-headless` (`llm:llm-headless`, `2770`).
- **One polkit rule** `/etc/polkit-1/rules.d/50-llm-headless.rules` (power-off grant).
- **One helper** `/usr/local/bin/llm-headless-admin` (+ its copy at
  `/usr/local/lib/llm-headless/uninstall.sh`).

### Why we don't go lower
- **Lingering a third-party account** needs root; we deliberately use a separate account so the
  LLM never touches your home.
- **Power-off**: polkit authorizes only *active sessions* (`allow_active:yes`, else
  `auth_admin_keep`); an idle service account must go through the rule. Irreducible in every
  design.

---

## 8. Uninstall

```bash
sudo ./uninstall.sh                 # CLI
KEEP_DATA=1 sudo ./uninstall.sh     # back the model up first (~11 GB)
```

or, from the GUI: **LLM headless → Uninstall** (pkexec password prompt). Everything the
installer created is removed: account, group, images, data, shared dir, polkit rule, helper, and
the per-user CLI/GUI files.

---

## 9. License

MIT — see [LICENSE](LICENSE).
