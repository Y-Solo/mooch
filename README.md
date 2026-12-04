# LLM headless

Run a local LLM (via [Strata](https://github.com/Niko1221/Strata)) on a gaming PC
**on demand**: wake it over the network, serve OpenAI-compatible requests, cut the LLM the
moment a human logs in, and power the machine off when idle.

- **Zero handshake** — the client only (1) wakes the PC (Wake-on-LAN) and (2) calls the API.
  The PC never calls back.
- **Rootless containers** — two Quadlet units run under a dedicated `llm` service account.
- **Isolated LLM** — the model container has no system bus, no home, a read-only root, and
  listens only on `127.0.0.1`.
- **Minimal root** — the installer only creates an account, enables linger, and copies two
  Quadlet files (plus, at most, a single polkit rule).

> **Tested target.** Development and testing focus on **Fedora Atomic "Bluefin"**
> (GNOME/Wayland, immutable). Other distributions (rolling, LTS, immutable) are **expected** to
> work — the design deliberately keeps everything in containers and out of `/usr` — but they
> are **not validated**. Please report results on other distros.

---

## 1. Principle

| Step | Who | What |
|---|---|---|
| Wake | client | WoL magic packet (no dialogue with the PC) |
| Boot | PC | normal boot → **GDM login screen** (no autologin) |
| LLM ready | `llm` container | Strata loaded, API on `127.0.0.1:8080` |
| Use | client | calls `http://<pc>:8081/v1/...` (IP allowlist + optional token) |
| Human logs in | `llm-controller` | detects the login → **cuts the LLM** (GPU returned to the desktop) |
| Idle | `llm-controller` | after `IDLE_TIMEOUT` s with no human and no request → **poweroff** |

---

## 2. Architecture (two containers, maximum isolation)

```
                 LAN
                  │  :8081  (IP allowlist + optional token)
                  ▼
        ┌──────────────────────────────────────────┐
        │ llm-controller   (Network=host)           │
        │  • API entry → relays to 127.0.0.1:8080    │
        │  • reads logind (SYSTEM bus)              │  ← only container with the bus
        │  • human login → writes /ctrl/stop         │
        │  • idle         → powers off              │
        └───────────────┬──────────────────────────┘
                        │ /ctrl/stop flag (shared file)
                        ▼
        ┌──────────────────────────────────────────┐
        │ llm   (ISOLATED container)                 │
        │  • Strata + GPU (CDI)                      │  ← NO system bus
        │  • exposed only on 127.0.0.1:8080          │
        │  • no home, cap-drop ALL, ro rootfs        │
        └──────────────────────────────────────────┘
```

- **`llm`** sees neither your home, nor the system bus, nor the LAN. Its only writable volume
  is the model volume (`/data`).
- **`llm-controller`** is the only container that touches the system bus (for `logind`). The LLM
  is cut through **no podman socket at all** — just a flag file the LLM reads (mounted read-only).
- `Network=host` for the controller is what lets the IP allowlist see the client's **real** IP.

---

## 3. Files

```
llm-headless/
├── LICENSE
├── version
├── config/llm.env                      # ports, allowlist, token, idle, model…
├── quadlet/
│   ├── llm.container                   # → user unit "llm.service"
│   └── llm-controller.container        # → user unit "llm-controller.service"
├── llm/                                # LLM image = Strata + supervisor (shell)
├── controller/                         # controller image = Fedora + python3
├── polkit/50-llm-headless.rules        # the ONLY privileged-grant file (1 rule)
├── install.sh                          # ROOT (once)
└── uninstall.sh                        # ROOT
```

Everything deployed lives in `/home/llm/…` (plus, at most, one polkit rule in `/etc`).

---

## 4. Install

```bash
git clone https://github.com/Y-Solo/llm-headless
sudo ~/llm-headless/install.sh
```

The installer stops any legacy system if present (freeing the GPU and port), creates the `llm`
account, enables linger, deploys the config and Quadlets, builds the two images, and starts the
services. After install, choose a model (no root):

```bash
llm-models pull inkling-2-mini/SQ-10
```

Verify:

```bash
systemctl --user -M llm@ status llm.service llm-controller.service
journalctl --user -M llm@ -u llm-controller -f
curl -s http://127.0.0.1:8081/health        # -> ok
curl -s http://127.0.0.1:8081/v1/models      # -> the Strata model
```

Uninstall:

```bash
sudo ~/llm-headless/uninstall.sh              # removes the llm account + data
KEEP_DATA=1 sudo ~/llm-headless/uninstall.sh  # backs the model up first
```

---

## 5. Configuration (`/home/llm/.config/llm-headless/llm.env`)

| Key | Role |
|---|---|
| `PROXY_PORT` | API entry on the LAN (default `8081`) |
| `ALLOWED_CLIENTS` | IPs allowed on the API entry |
| `CLIENT_API_KEY` | expected Bearer token (empty = allowlist only) |
| `IDLE_TIMEOUT` | seconds without request **and** without a human → poweroff |
| `NON_HUMAN_USERS` | sessions ignored (`llm`, `gdm`, `gdm-greeter`) |
| `API_KEY` | internal Strata key |

### API contract (for clients)

- `GET :8081/health` → `200 "ok"` (controller is up). **Does not** rearm the idle timer — a
  liveness ping never keeps the PC on.
- Any `:8081/v1/*` → relayed to the LLM. **Rearms** the idle timer on every call.
- **`X-LLM-State`** header on every response:
  - `free` → nobody logged in: the LLM is loading **or** answering (check `/v1/models`).
  - `busy` → a human is using the PC: the LLM is cut **for good** this boot.
- So: `200 /v1/models` = ready; `503` + `busy` = occupied (give up); `503` + `free` = **still
  loading** (retry until timeout).

---

## 6. Minimal root — summary

- **Account** `llm` (`useradd -m`: allocates subuid/subgid → rootless podman works).
- **`loginctl enable-linger llm`** (containers start at boot without a login).
- **Copy the Quadlets** into `~llm/.config/containers/systemd/`.

That's it. No system unit, no script in `/usr/local`, nothing in `/etc` — except **one** polkit
rule (`/etc/polkit-1/rules.d/50-llm-headless.rules`) and **only if** `install.sh` finds that the
`llm` account was denied `CanPowerOff` (removed by `uninstall.sh`).

### Why we don't go lower
- **Lingering a third-party account** (`enable-linger llm`) needs root; for *yourself*
  (`set-self-linger` = `allow_any:yes`) it's free — but we want a separate account.
- **Quadlets** in `~/.config/containers/systemd/`: zero root. Only writing into `/home/llm`
  needs root.
- **Power-off**: polkit authorizes only *active sessions* (`allow_active:yes`, else
  `auth_admin_keep`) → an idle service account must go through the rule. Irreducible in every
  design.
- **`systemctl set-default graphical.target`**: root, but it simply reverts the setting left by
  the legacy project (multi-user default).

---

## 7. Validated vs. to validate

**Validated rootless on the test machine:**
- `logind` works inside the controller container (bus + `/run/systemd/system` mounts).
- Login detection → writing the `/ctrl/stop` flag.
- API relay `:8081 → 127.0.0.1:8080` (returns the Strata model), real client IP respected
  (spoofable headers ignored).
- LLM supervisor: stays alive without the flag, exits 0 when it appears.
- Quadlet parsing by the podman generator (no invalid keys).

**Validated at real boot:** boot → greeter → model loaded → login → cut → idle → poweroff.

---

## 8. License

MIT — see [LICENSE](LICENSE).
