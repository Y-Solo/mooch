# Compatibility

## Tested target

**Fedora Atomic "Bluefin"** — a **bootc**-based immutable image, GNOME/Wayland.
This is the only distribution the project has actually been validated on.

Other distributions are **expected** to work (everything lives in containers and out of
`/usr`), but they are **not validated**. Reports welcome.

## Requirements

| Requirement | Why | Notes |
|---|---|---|
| **podman ≥ 4.4** | Quadlet (systemd generator) | ≥ 5.0 recommended |
| **Quadlet** | turns `*.container` files into user services | in podman since 4.4 |
| `newuidmap` (**uidmap**) | rootless user namespaces | usually preinstalled |
| `pasta` **or** `slirp4netns` | rootless container networking | pasta is the modern default |
| `fuse-overlayfs` | rootless image storage (optional) | not needed with a kernel ≥ 5.11 |
| **NVIDIA Container Toolkit** + CDI | GPU access (`nvidia-ctk cdi generate`) | NVIDIA only |
| NVIDIA driver ≥ 580 (cuda13) or 575–579 (cuda12) | engine compatibility | see Strata docs |

The installer **detects** these and prints the exact command for your distro if one is missing.

## Rough support matrix

| Family | Distributions | Notes |
|---|---|---|
| Immutable / Atomic | Fedora Atomic, **Bluefin**, Bazzite, uBlue, openSUSE MicroOS | native (rootless); install to `~/.local`, no layering |
| Rolling | Arch, openSUSE Tumbleweed, Fedora | recent podman provided |
| LTS | Debian/Ubuntu LTS, RHEL | ✅, but **podman ≥ 4.4** may need backports/upgrade |

Immutable systems: if `podman` is present, nothing else needs layering — the CLI goes to
`~/.local` and the only root-owned file is the privileged helper in `/usr/local`.

## Update-robustness

- Nothing is written to `/usr` except the helper in `/usr/local`; nothing to `/etc` except the
  polkit rule and the Wake-on-LAN link → survives `rpm-ostree`, `bootc`, `apt`, `pacman` upgrades.
- Container images are pinned (never `:latest`).
- The installer is **idempotent**: re-run it after any major upgrade to re-verify.

## The per-user "try" service

`mooch try` installs one extra **user** Quadlet (`~/.config/containers/systemd/mooch-try.container`)
and nothing else — no package, no image layer, no system file. It is bound to the graphical session
(`PartOf=graphical-session.target`), so it stops when you log out even on a system with **lingering**
enabled, and it never survives the session.

One caveat: the container reaches the shared store through the `mooch` group, and that group must be
present in your **systemd session** — which happens only after a full re-login (or a reboot), not
with `newgrp` alone. If the group is missing, `mooch try` says so plainly instead of failing quietly.

## Engines

Whatever the engine, the LLM runs in a container: the engine is a descriptor in
`/var/lib/mooch/engines/<name>.conf`, and the installer wraps its **pinned** image with MOOCH's
supervisor. Adding an engine is dropping a file — no code change, no new system file, nothing in
`/usr`. The models of every engine live in one shared volume, and engines that read GGUF also share
one folder (`/var/lib/mooch/data/gguf`).

`strata` is the engine MOOCH is **tested** with. `llamacpp` and `polystrata` ship as descriptors but
are **experimental**: they run the same way, they are simply not what the project exercises.

`polystrata` has no prebuilt image, so the installer **compiles it from a pinned ref during the
build** (`tools/docker/Dockerfile.src`, a CUDA 13 base): that is a one-time ~25-minute build, and it
happens inside the image — nothing is installed on the host. Narrow the build to your own card by
setting `CUDA_ARCHITECTURES` in its descriptor (86 = RTX 30, 89 = RTX 40, 120 = RTX 50).
