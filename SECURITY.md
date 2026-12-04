# Security

Plain-language summary first, then the details.

## In one paragraph

MOOCH runs a **local** LLM on your own machine and serves it to the computers you choose on your
LAN. Nothing is exposed to the internet. Only an **IP allowlist** (plus an optional token) can
reach it. The model runs in an **isolated container** with no access to your home or to the system
bus. Installing needs `root` once; day-to-day use (choosing and downloading models) needs **no**
privileges at all. Uninstalling removes everything it created.

## What it listens on

- The only network listener is the API entry on **port 8081**, on the LAN.
- **Everything** it serves is gated by the IP allowlist (`ALLOWED_CLIENTS`): an address that is not
  listed gets `403`, including on `GET /health`.
- The optional `CLIENT_API_KEY` adds a Bearer-token check on top, for the API and model endpoints
  (`/v1/*`, `/models`, `/config`). `GET /health` deliberately needs **no** token, so a liveness
  probe can never be mistaken for real use.
- The LLM itself listens on **`127.0.0.1:8080`** only — never on the LAN.
- The allowlist uses the **real** TCP client IP; spoofable headers (`X-Forwarded-For`) are ignored.

## Requests are bounded

- A request body larger than **32 MiB** is refused with `413` *before* it is read, and a malformed
  `Content-Length` with `400` — a client cannot make the controller exhaust its memory.
- Model names are validated against `[A-Za-z0-9._+-]` before being written to `models.conf` (which
  a shell later reads), so a crafted name cannot smuggle anything into that file.
- The optional token is compared in **constant time** (`hmac.compare_digest`).

## Isolation

- The `llm` container: **no system bus, no home mounted, `cap-drop ALL`, `no-new-privileges`,
  read-only root filesystem**, with writable `tmpfs` for `/tmp` and `/run`. Its only writable
  volume is the model store, which lives inside `/var/lib/mooch/data` — the one directory the
  `mooch` group can write to, so you can list and delete models without root.
- The `llm-controller` container is the only one that sees the system bus (needed for `logind`).
  It is **also read-only**, with all capabilities dropped.
- The LLM is paused when a human logs in by writing a **plain file** (`/var/lib/mooch/stop`), and
  resumed when nobody is at the keyboard — again by that plain file, so the AI comes back without a
  reboot. A second flag (`/var/lib/mooch/try`, set only while `mooch try` runs) keeps the LLM off
  the GPU the same way. There is no podman socket and no container API involved.
- **SELinux separation is disabled** for both containers. That is deliberate: MOOCH needs three
  things the stock SELinux container policy denies, and each one is normally fixed by installing a
  policy module on the **host** (`semodule -i`, plus `semanage fcontext` for the shared directory):
  1. reading `/var/lib/mooch`, which **you** write — your writes carry an ordinary host label, which
     `container_t` may not read (relabeling with `:z` fixes the files present when the container
     starts, but not the ones you write afterwards);
  2. talking to the **system D-Bus** (the controller, for `loginctl` and the power-off), which needs
     an explicit `container_t → system_dbusd_t` allow rule;
  3. reaching the **NVIDIA GPU** through CDI, another well-known case that needs a policy module on
     Universal Blue / Fedora Atomic images.
  Disabling the label is therefore what keeps MOOCH working with **no host configuration at all**.
  What compensates is **rootless podman**: the container's "root" is the unprivileged `llm` account,
  which owns nothing of yours — a container escape lands on a UID that cannot read your home.
  (If your host runs SELinux *disabled* — check with `getenforce` — this setting is simply a no-op.)

## Privileges

- **Install**: `root` once — create the `llm` account and the `mooch` group, enable linger, copy
  two Quadlet files, create one shared directory, install one polkit rule, one Wake-on-LAN link
  and one helper. It also drops one **per-user** Quadlet (`mooch-try`, in the human's own home,
  started on demand by `mooch try`) and adds the human to `systemd-journal` so `mooch logs` needs
  no root. Nothing in `/usr` except the helper; nothing in `/etc` except those two files.
- **Daily use**: none. `mooch` writes a group-writable file; the LLM restarts itself. `mooch try`
  runs as your own rootless container, bound to your graphical session, and needs no root either.
- **Uninstall / restart**: from a terminal — `mooch uninstall` / `mooch restart` (they call
  `sudo mooch-admin ...`), or plainly `sudo ./uninstall.sh`. No custom passwordless rule.

## Supply chain

- Releases ship a `SHA256SUMS` file and a **keyless cosign** signature in `mooch.tar.gz.bundle`
  (Sigstore, GitHub OIDC). Verify the download before running it:

  ```bash
  cosign verify-blob \
    --bundle mooch.tar.gz.bundle \
    --certificate-identity-regexp '^https://github.com/Y-Solo/mooch/' \
    --certificate-oidc-issuer https://token.actions.githubusercontent.com \
    mooch.tar.gz

  sha256sum -c SHA256SUMS
  ```

- Container images are **pinned**: the engine image to an exact version or, better, an `@sha256:`
  digest; the Fedora base to a release tag (`fedora:43`) — never a bare `:latest`. The installer
  **refuses** an engine whose descriptor pins a moving `:latest`. (A **git** ref is a different
  thing: `BUILD_REF=latest` is resolved to a concrete tag at build time — see *Engines and the
  supply chain*.)
- The release workflow pins every GitHub Action to a **full commit SHA**, and checks the repository
  out with `persist-credentials: false`.

## Engines and the supply chain

MOOCH runs **any** engine: each one is a file, `engines/<name>.conf`, that says where its image comes
from and how to start it. What that changes for trust:

- **`strata`, `llamacpp`** — a **prebuilt upstream image**, pinned in the descriptor: a version tag,
  or an `@sha256:` digest (llama.cpp is digest-pinned). MOOCH verifies nothing about them; they are
  the upstream projects' images, and the descriptor names the exact bytes.
- **`polystrata`** — no prebuilt image exists, so the installer **builds it on your machine** from
  the upstream repository. The trust anchor is a **git commit**, not a signature: read it before you
  install, the way you would read `install.sh`. The descriptor ships `BUILD_REF=latest`, which the
  installer resolves to a concrete release tag **before it builds anything** (GitHub's
  `releases/latest` excludes prereleases), prints, and records in `<shared>/engines/polystrata.built`
  together with the commit — so a fresh install tracks upstream, and you can still see exactly which
  commit you got. Pin an exact tag (`BUILD_REF=v0.2.20-poly.10`) or pass `--engine-ref <tag>` for a
  reproducible build.
- Whatever the engine, **the isolation is unchanged**: rootless container, no system bus, no home,
  read-only root filesystem, `cap-drop ALL`. And the release's own cosign signature covers MOOCH's
  scripts — never an engine image.

Adding an engine is dropping a descriptor in `engines/`. MOOCH refuses one that has neither an image
nor a pinned source, or that pins `:latest`.

## Deliberately not included

Kept simple on purpose — these were considered and left out:

- **No TLS.** The traffic never leaves your LAN, and the LLM only listens on loopback. If you do
  not trust your LAN, put the API behind a reverse proxy that terminates TLS.
- **No rate limiting.** Only allowlisted addresses can reach the port at all; a rate limiter would
  add moving parts for a threat the allowlist already covers.
- **No user accounts / OAuth.** There is exactly one client: your always-on machine.

## Reporting a vulnerability

Open a private security advisory on GitHub
(https://github.com/Y-Solo/mooch/security/advisories/new) rather than a public issue.
