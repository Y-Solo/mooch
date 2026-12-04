# Security

Plain-language summary first, then the details.

## In one paragraph

This tool runs a **local** LLM on your own machine and serves it to the computers you choose on
your LAN. Nothing is exposed to the internet. Only an **IP allowlist** (and an optional token)
can reach it. The model runs in an **isolated container** with no access to your home or to the
system bus. Installing needs `root` once; day-to-day use (choosing/downloading models) needs
**no** privileges at all. Uninstalling removes everything it created.

## What it listens on

- The only network listener is the API entry on **port 8081**, bound to the LAN, and reachable
  **only** from the IPs in `ALLOWED_CLIENTS` (plus `127.0.0.1`).
- The LLM itself listens on **`127.0.0.1:8080`** only — never on the LAN.
- An optional `CLIENT_API_KEY` adds a Bearer-token check on top of the allowlist.
- The allowlist uses the **real** TCP client IP; spoofable headers (`X-Forwarded-For`) are
  ignored.

## Isolation

- The `llm` container: **no system bus, no home mounted, `cap-drop ALL`, `no-new-privileges`,
  read-only root filesystem**. Its only writable volume is the model volume.
- The `llm-controller` container is the only one with the system bus (needed for `logind`).
- The LLM is cut when a human logs in by writing a **plain file** — there is no podman socket
  and no container API.

## Privileges

- **Install**: `root` once — create the `llm` account and the `llm-headless` group, enable
  linger, copy two Quadlet files, create one shared directory, install one polkit rule and one
  helper. Nothing in `/usr` except the helper; nothing in `/etc` except the polkit rule.
- **Daily use**: none. `llm-models` writes a group-writable file; the LLM restarts itself.
- **Uninstall / restart** (GUI): `pkexec` asks for an administrator password (polkit's stock
  policy) — there is no custom passwordless rule.

## Supply chain

- Releases ship a `SHA256SUMS` file and a **keyless cosign** signature (Sigstore, GitHub OIDC).
  Verify with:

  ```bash
  cosign verify-blob \
    --certificate-identity-regexp '^https://github.com/Y-Solo/llm-headless/' \
    --certificate-oidc-issuer https://token.actions.githubusercontent.com \
    --signature llm-headless.tar.gz.sig llm-headless-<ver>.tar.gz
  ```

- Container images are **pinned by tag** (never `:latest`), so an OS update never silently
  changes what runs.

## Reporting a vulnerability

Open a private security advisory on GitHub
(https://github.com/Y-Solo/llm-headless/security/advisories/new) rather than a public issue.
