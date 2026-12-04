# Publishing "MOOCH" — architecture plan (late-2026 practices)

> Goal: anyone can install it **simply and safely** on their distro; **I** can reinstall it in
> one line after a wipe; it can be **uninstalled from the GUI**. **No model is shipped and no
> catalog is maintained**: the user downloads any model they want, without restriction,
> **without root**.

Repo: `github.com/Y-Solo/mooch` · License: **MIT** · Language: **English**.

> **Historical planning note.** This captured the research and the decisions *before* the build.
> One thing changed along the way: the desktop GUI (zenity / `.desktop`) was dropped — MOOCH is
> **terminal-only**. Where this document says "zenity panel", "GUI uninstaller" or "pkexec",
> read "the `mooch` CLI" and `sudo mooch-admin`.
>
> **Also since the build:** the login-cut is no longer "for the whole boot" — the LLM resumes on
> its own once nobody is at the keyboard, and a second flag (`try`) lets a test instance
> (`mooch try`) hold the GPU in the user's own session. And the engine is no longer hard-coded to
> Strata: it is a descriptor (`engines/<name>.conf`), `strata` / `polystrata` / `llamacpp` ship,
> and `--engine` picks the one the session runs. See the READMEs.

---

## 0. TL;DR

A **system** component (boot service, GPU, poweroff) fits **no** desktop-app format:

| Format | Verdict | Why |
|---|---|---|
| Flatpak | ❌ | sandboxed GUI apps; no boot service |
| AppImage | ❌ | single binary, no install; no daemon |
| Snap | ⚠️ | can do daemons, but snapd is Ubuntu-first → not cross-distro |
| **GitHub + Releases + `install.sh` one-liner** | ✅ | the pattern of system tools (Docker, Tailscale, k3s, rustup) |

**Chosen stack**: public GitHub repo, idempotent multi-distro `install.sh`, **Releases**
(tarball + `SHA256SUMS` + optional cosign), a **GUI uninstaller** (zenity + pkexec), and
**Ollama-style model commands** (`mooch pull …`) usable **without root**.

---

## 1. Public repo layout

```
mooch/
├─ README.md                      ← English (primary)
├─ LICENSE                        ← MIT
├─ install.sh                     ← one-liner entry (root): prerequisites + deploy
├─ uninstall.sh                   ← CLI uninstall (root)
├─ version
├─ config/mooch.env.default
├─ controller/  llm/              ← Containerfiles + code
├─ quadlet/                       ← llm.container, llm-controller.container
├─ polkit/50-mooch.rules   ← the ONLY privileged-grant file (1 rule)
├─ admin/mooch-admin       ← single root helper (pkexec): uninstall/restart/poweroff
├─ cli/
│  ├─ mooch                  ← model CLI, NO root (Ollama-style)
│  └─ mooch                ← status/control CLI, NO root
├─ gui/
│  ├─ mooch.desktop
│  └─ mooch-panel          ← zenity panel (Status / Models / Uninstall)
├─ docs/INSTALL.md MODELS.md SECURITY.md UNINSTALL.md COMPAT.md
└─ dist/make-release.sh           ← tarball + SHA256SUMS (+ cosign)
```

**Fresh-machine install = 1 line:**
```bash
curl -fsSL https://raw.githubusercontent.com/Y-Solo/mooch/main/install.sh | sudo bash
```
Plus the safe "download, read, run" alternative in the README.

---

## 2. Installer best practices (bettercli.org / humanly.is / safeguard.sh, 2026)

- **`set -eu`**, everything inside **`main()` called on the LAST line** → a truncated download
  runs nothing.
- **`curl -fsSL`**, single source, **version-pinned URL** (`…/v1.0.0/install.sh`).
- **Say what will change**; root only to install (never for daily use).
- **Idempotent** (re-running after an OS update never breaks anything).
- Release ships **`SHA256SUMS`** (+ optional **keyless cosign**).

---

## 3. Releases & integrity

- Semantic tags (`v1.0.0`) → GitHub Actions builds the tarball.
- Assets: `mooch-<ver>.tar.gz`, `….sha256`, `SHA256SUMS`.
- **Keyless cosign** (GitHub OIDC) + `cosign verify-blob` documented in `SECURITY.md`.
- Optional SBOM (syft).

---

## 4. Distro compatibility — never break on updates

**Preferred and only-tested target: Fedora Atomic "Bluefin" (GNOME/Wayland, immutable).**
State it verbatim in the README: "tested only on X; other distros should work but are unvalidated."

**Robustness rules:**
1. **Nothing in `/usr`** (immutable-friendly); **nothing in `/etc` except one polkit rule and one
   Wake-on-LAN link** → survives `rpm-ostree` / `apt` / `pacman` upgrades.
2. **Container images pinned** (never `:latest`) → an OS update never changes the LLM.
3. **Only hard prerequisite: podman ≥ 4.4** (Quadlet). Everything else is detected/explained.
4. **Idempotent installer** → re-run after each update to re-verify.
5. **Rootless + user services** (linger) → no system package to layer.

| Family | Distros | Notes |
|---|---|---|
| Immutable/Atomic | Fedora Atomic, Bluefin, uBlue, openSUSE MicroOS, Bazzite | ✅ native (rootless) |
| Rolling | Arch, openSUSE TW, Fedora | ✅ recent podman |
| LTS | Debian/Ubuntu LTS, RHEL | ✅, but **podman ≥ 4.4** may need backports/upgrade |

Detected prerequisites: `podman≥4.4`, `uidmap`, `slirp4netns`, `fuse-overlayfs`,
**NVIDIA Container Toolkit** + CDI (`nvidia-ctk cdi generate`), NVIDIA driver ≥ 580/575.
Missing → **clear message + exact command** (never a silent failure).

---

## 5. Model management — Ollama-style, **no catalog**, **no root** ⭐

- **No list to maintain.** The command passes the choice **straight through** to Strata, which
  downloads it from HuggingFace. Unrestricted:
  ```bash
  mooch pull qwen/IQ3_XXS
  mooch pull inkling-2-mini/SQ-15
  mooch pull hy4-flash/SQ-64
  mooch add-file /path/my-model.gguf     # local model (MODEL_PATH)
  mooch ls                               # active + installed
  mooch rm <model>                        # frees space
  ```
- **No root.** Models are downloaded **by the Strata container** (service account `llm`) into a
  store that lives in the shared directory, so the user manages it directly:
  ```
  /var/lib/mooch/          (created ONCE by the installer; group "mooch", g+w)
  ├─ models.conf      ← FAMILY/MODEL — user-writable, no root
  ├─ settings.conf    ← idle timeout, allowed clients
  ├─ known.list       ← the refs the remote agent may ask for
  ├─ stop             ← login-cut flag
  └─ data/            ← model store (mounted at /data, filled by Strata)
  ```
  The container **supervisor** re-reads `models.conf` and restarts Strata → download. The container
  runs with `--umask=0002`, so everything it writes stays group-writable.
  The end user **never needs root or sudo** to manage models.
- **Listing and deleting without root**: `mooch ls` walks the store and shows what each entry
  weighs, and `mooch rm` deletes one. The API's `GET /models` still serves the *refs* (family/model)
  to the remote agent, which the store's folder names do not provide.
- **Safety** comes from the **platform**, not a list: HTTPS to HuggingFace only, isolated
  container, network allowlist. For a local file, SHA256 is computed and shown.

> **Why no catalog**: a catalog is a maintenance burden and an artificial limit. We delegate
> model knowledge to Strata and safety to isolation + HTTPS. Like Ollama: pull what you want.

---

## 6. Reporting the model list to the NAS Hermes

- Controller: `GET /models` → JSON (active model + installed + state).
- NAS orchestrator (`:9140`) relays `GET :9140/models` → the NAS Hermes can list/**choose** the
  PC's model. A plain `GET`, no handshake.

---

## 7. Privilege model — polkit analysis & decision

The **only** privileged runtime action is "power off when idle". The `llm` account has no seat,
so logind treats it as "other" and something must grant it. Researched options:

| Option | Files | Live-apply | Verdict |
|---|---|---|---|
| **polkit rule** | **1** | ✅ polkitd auto-reloads | **chosen** — surgical, stable JS API since 2012 |
| sudoers.d | 1 | ✅ | sudo in a rootless container is painful (setuid + mounted sudoers) |
| logind `IdleAction=poweroff` | 1 drop-in | ❌ needs a logind restart | 🔴 global effect (powers off an idle *desktop* too), more surprising |
| root systemd path+service | 2 units | ✅ | more system files |

Facts that decide it:
- `idle` inhibitors are **unprivileged** (stock polkit `inhibit-block-idle=yes`), but they only
  *block* an idle action — the privileged poweroff still needs a grant.
- **pkexec** (GUI uninstall) uses polkit's **stock** policy (a password prompt) → **no custom
  rule** for uninstall.

**Decision:** ship **exactly one** declarative file — a single polkit rule letting the service
account power off. Backend is **pluggable** (`--poweroff-backend=auto|polkit|none`).

---

## 8. Security — plain-language summary

1. **Nothing listens on the network** except the API entry `:8081`, **IP-allowlisted**.
2. **The LLM is isolated**: container with no system bus, no home, read-only root.
3. **Minimal root**: 1 service account + 2 Quadlets + **1** polkit rule + 1 shared dir.
4. **Daily use needs no root**: choosing/downloading a model requires no privilege.
5. **No model shipped**; HTTPS only.
6. **Clean one-click uninstall**: everything the installer created is removed.

---

## 9. Reinstalling after a wipe

1. Reinstall the distro. 2. Install prerequisites (installer does/documents it).
3. **One line**: `curl -fsSL … | sudo bash`. 4. `mooch pull …` → running again.

*(Future option: uBlue/bootc profile — out of scope for v1, KISS.)*

---

## 10. Phases

- [ ] **P0** Repo: LICENSE (MIT), README (EN), layout, `version`.
- [ ] **P1** Multi-distro installer: prerequisite detection, clear messages, one-liner.
- [ ] **P2** Releases: GitHub Actions → tarball + `SHA256SUMS` (+ cosign).
- [ ] **P3** Shared dir + root helper + ONE polkit rule.
- [ ] **P4** Models: `mooch` (pull/add-file/ls/rm, no root) + `reload` supervisor + zenity page.
- [ ] **P5** NAS reporting: `/models` on controller + orchestrator.
- [ ] **P6** GUI uninstaller: `.desktop` + zenity panel + pkexec.
- [ ] **P7** Docs: INSTALL / MODELS / SECURITY / UNINSTALL / COMPAT.

---

## 11. Decisions (locked)

- Repo: **`github.com/Y-Solo/mooch`**.
- License: **MIT**.
- Language: **English** (docs, code, messages).
- Isolation: **keep the dedicated `llm` service account** (isolated, headless before login).
- Poweroff backend: **one polkit rule** (pluggable).
