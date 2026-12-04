#!/usr/bin/env bash
# =============================================================================
# MOOCH — installer (root, run once):   sudo ./install.sh
# Reversible:                                   sudo ./uninstall.sh
#
# Multi-distro. Everything it deploys lives in the "llm" service account's home
# (plus, at most, ONE polkit rule in /etc). Root is used only to: create the
# account, enable linger, copy two Quadlet files, build the two images, and
# install that single polkit rule if it is needed.
#
# Safety: this file is only a set of function definitions. Nothing runs until
# main() is called on the LAST line, so a truncated download executes nothing.
# =============================================================================
set -euo pipefail

SELF="$(cd "$(dirname "$0")" && pwd)"
VERSION="$(cat "$SELF/version" 2>/dev/null || echo unknown)"

LLM_USER=llm
LLM_HOME="/home/$LLM_USER"
UNIT_DIR="$LLM_HOME/.config/containers/systemd"
CFG_DIR="$LLM_HOME/.config/mooch"
# Shared control dir (group-writable) so the human user manages models with NO root.
LLM_GROUP="mooch"
SHARED_DIR="/var/lib/mooch"
# The engine's data store lives INSIDE the shared dir: one place for MOOCH data,
# and the "mooch" group can list and delete models without root.
DATA_DIR="$SHARED_DIR/data"
LEGACY_DATA_DIR="$LLM_HOME/strata-data"
CALLER="${SUDO_USER:-}"
POLKIT_RULE_NAME="50-mooch.rules"
POLKIT_RULE="/etc/polkit-1/rules.d/$POLKIT_RULE_NAME"
LEGACY_POLKIT_RULE="/etc/polkit-1/rules.d/49-llm-poweroff.rules"

STRATA_VER="0.2.20"
STRATA_IMAGE=""             # chosen from the detected GPU unless --strata-image
POWEROFF_BACKEND="auto"     # auto | polkit | none
IDLE_TIMEOUT_ARG=""         # seconds idle before power-off (empty = keep default / ask)
DRY_RUN=0

# --- output helpers ----------------------------------------------------------
# Colour only on a real terminal, and honour NO_COLOR (https://no-color.org).
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
    C_CYAN='\033[1;36m'; C_GREEN='\033[1;32m'; C_YELLOW='\033[1;33m'
    C_RED='\033[1;31m'; C_BLUE='\033[1;34m'; C_DIM='\033[2m'; C_OFF='\033[0m'
else
    C_CYAN=; C_GREEN=; C_YELLOW=; C_RED=; C_BLUE=; C_DIM=; C_OFF=
fi

log()  { printf '\n%s▸%s %s\n' "$C_CYAN" "$C_OFF" "$*"; }
ok()   { printf '    %s✓%s %s\n' "$C_GREEN" "$C_OFF" "$*"; }
warn() { printf '    %s!%s %s\n' "$C_YELLOW" "$C_OFF" "$*" >&2; }
die()  { printf '    %s✗%s %s\n' "$C_RED" "$C_OFF" "$*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }
run()  { if [ "$DRY_RUN" = 1 ]; then printf '    %s[dry-run]%s %s\n' "$C_DIM" "$C_OFF" "$*"; else "$@"; fi; }

banner() {
    printf '\n%s' "$C_BLUE"
    _row() { local w=61 t="$1"; printf '  |%s%*s|\n' "$t" "$(( w - ${#t} ))" ""; }
    printf '  +%s+\n' "$(printf '%*s' 61 '' | tr ' ' '-')"
    _row ""
    _row "    M O O C H"
    _row "    ---------"
    _row "    Model On Otherwise-Chill Hardware"
    _row ""
    _row "    Your gaming PC, quietly moonlighting as an AI server."
    _row ""
    printf '  +%s+\n' "$(printf '%*s' 61 '' | tr ' ' '-')"
    printf '%s' "$C_OFF"
}

intro() {
    printf '  %sHere is what I am about to do (needs root, once):%s\n\n' "$C_DIM" "$C_OFF"
    cat <<'TXT'
   1. Look at your system (podman, GPU, drivers) and tell you what is missing
   2. Create a small, dedicated service account named "llm"
   3. Install two container services that run as that account - isolated
   4. Leave you a tiny helper so you can pick models later, with no root
   5. Print a ready-to-paste prompt for the Hermes Agent on your mini-PC

  It writes nothing to /usr except one helper, and to /etc only two small files:
  one polkit rule and one Wake-on-LAN link. Uninstall puts everything back.

  Along the way it will ask you one question: after how long of inactivity
  the PC should power itself off.
TXT
    printf '\n'
}

spin() {  # spin "message" -- command args...   (quiet on a terminal, shows on failure)
    local msg="$1"; shift
    if [ "$DRY_RUN" = 1 ] || [ ! -t 1 ]; then run "$@"; return $?; fi
    local out; out="$(mktemp)"
    "$@" >"$out" 2>&1 &
    local pid=$! i=0 frames='⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏'
    while kill -0 "$pid" 2>/dev/null; do
        printf '\r    %s %s' "${frames:i%10:1}" "$msg"
        i=$((i+1)); sleep 0.1
    done
    wait "$pid"; local rc=$?
    printf '\r\033[K'
    if [ "$rc" -ne 0 ]; then
        warn "$msg — failed (output below)"
        sed 's/^/      /' "$out" | tail -25
    fi
    rm -f "$out"
    return "$rc"
}

usage() {
    cat <<'EOF'
MOOCH installer (must run as root).

Usage: sudo ./install.sh [options]

Options:
  --strata-image TAG     Force the Strata image tag (default: auto from GPU)
  --poweroff-backend B   auto (default) | polkit | none
  --dry-run              Detect everything and print the setup prompt, change nothing
  -h, --help             This help

The installer asks one question: after how long of inactivity the PC should power
itself off. You can change it any time later with:  mooch set idle <seconds>

Examples:
  sudo ./install.sh
  sudo ./install.sh --dry-run
EOF
}

# --- argument parsing --------------------------------------------------------
parse_args() {
    while [ $# -gt 0 ]; do
        case "$1" in
            --strata-image) STRATA_IMAGE="${2:-}"; shift 2 ;;
            --strata-image=*) STRATA_IMAGE="${1#*=}"; shift ;;
            --poweroff-backend) POWEROFF_BACKEND="${2:-}"; shift 2 ;;
            --poweroff-backend=*) POWEROFF_BACKEND="${1#*=}"; shift ;;
            --dry-run) DRY_RUN=1; shift ;;
            -h|--help) usage; exit 0 ;;
            *) die "unknown option: $1 (try --help)" ;;
        esac
    done
}

# --- distribution & package-manager detection --------------------------------
PKG_MGR="unknown"
detect_distro() {
    if   [ -f /run/ostree-booted ] || have bootc; then PKG_MGR="immutable"  # immutable (Fedora Atomic, Bluefin, Bazzite…)
    elif have apt-get; then PKG_MGR="apt"
    elif have dnf;     then PKG_MGR="dnf"
    elif have pacman;  then PKG_MGR="pacman"
    elif have zypper;  then PKG_MGR="zypper"
    else PKG_MGR="unknown"; fi
    local id="unknown"
    [ -r /etc/os-release ] && id="$(. /etc/os-release; echo "${ID:-unknown}")"
    log "Distribution: ${id} (package manager: ${PKG_MGR})"
}

# Print the exact command to install packages on this distro.
pkg_hint() {  # pkg_hint <pkg...>
    case "$PKG_MGR" in
        apt)    echo "sudo apt update && sudo apt install -y $*" ;;
        dnf)    echo "sudo dnf install -y $*" ;;
        pacman) echo "sudo pacman -S --needed $*" ;;
        zypper) echo "sudo zypper install -y $*" ;;
        ostree|immutable) echo "brew install $*   # immutable OS; or: sudo bootc usr-overlay && sudo dnf install $*" ;;
        *)      echo "(install manually: $*)" ;;
    esac
}

# --- prerequisite checks -----------------------------------------------------
podman_ok() {
    have podman || return 1
    local v maj min
    v="$(podman --version 2>/dev/null | awk '{print $3}')"
    maj="${v%%.*}"; min="${v#*.}"; min="${min%%.*}"
    [ "${maj:-0}" -gt 4 ] || { [ "${maj:-0}" -eq 4 ] && [ "${min:-0}" -ge 4 ]; }
}

check_prereqs() {
    log "Checking prerequisites"
    if ! have podman; then
        die "podman is not installed. Install it with:  $(pkg_hint podman)"
    fi
    if ! podman_ok; then
        die "podman >= 4.4 is required (Quadlet). Found: $(podman --version). Upgrade podman (e.g. backports on LTS distros)."
    fi
    ok "podman $(podman --version | awk '{print $3}')"
    have newuidmap || warn "newuidmap (uidmap) missing -> rootless podman may fail. Install: $(pkg_hint uidmap)"
    have fuse-overlayfs || warn "fuse-overlayfs missing (optional). Install: $(pkg_hint fuse-overlayfs)"
    if ! have pasta && ! have slirp4netns; then
        warn "neither pasta nor slirp4netns found (rootless networking). Install: $(pkg_hint slirp4netns)"
    fi
}

# --- GPU detection -> choose the Strata image flavor -------------------------
detect_gpu() {
    log "Detecting GPU"
    local drv
    if have nvidia-smi && nvidia-smi -L >/dev/null 2>&1; then
        drv="$(nvidia-smi --query-gpu=driver_version --format=csv,noheader 2>/dev/null | head -1 | tr -d ' ')"
        drv_major="${drv%%.*}"
        if [ "${drv_major:-0}" -ge 580 ]; then
            STRATA_IMAGE="${STRATA_IMAGE:-ghcr.io/niko1221/strata:${STRATA_VER}-cuda13}"
            ok "NVIDIA driver ${drv} -> ${STRATA_IMAGE}"
        else
            STRATA_IMAGE="${STRATA_IMAGE:-ghcr.io/niko1221/strata:${STRATA_VER}-cuda12}"
            ok "NVIDIA driver ${drv} -> ${STRATA_IMAGE}"
        fi
        # NVIDIA Container Toolkit + CDI
        if [ -e /var/run/cdi/nvidia.yaml ] || [ -e /etc/cdi/nvidia.yaml ]; then
            ok "NVIDIA CDI present"
        elif have nvidia-ctk; then
            warn "CDI not generated; running: nvidia-ctk cdi generate --output=/etc/cdi/nvidia.yaml"
            run nvidia-ctk cdi generate --output=/etc/cdi/nvidia.yaml || warn "nvidia-ctk cdi generate failed"
        else
            warn "NVIDIA Container Toolkit missing (nvidia-ctk). Install it, then re-run."
            warn "Hint: $(pkg_hint nvidia-container-toolkit)"
        fi
    elif have rocminfo 2>/dev/null; then
        STRATA_IMAGE="${STRATA_IMAGE:-ghcr.io/niko1221/strata:${STRATA_VER}-rocm-gfx110x}"
        warn "AMD GPU detected -> defaulting to ${STRATA_IMAGE} (adjust with --strata-image for gfx120x/gfx1151)."
    else
        STRATA_IMAGE="${STRATA_IMAGE:-ghcr.io/niko1221/strata:${STRATA_VER}-cuda13}"
        warn "No supported GPU detected. Defaulting to ${STRATA_IMAGE}; override with --strata-image."
    fi
}

# --- network detection (real IP + MAC for the remote prompt / WoL) -----------
detect_network() {
    IFACE="$(ip -o route get 1.1.1.1 2>/dev/null | sed -n 's/.*dev \([^ ]*\).*/\1/p' | head -1)"
    [ -n "${IFACE:-}" ] || IFACE="$(ls /sys/class/net | grep -vE '^lo$' | head -1)"
    PC_IP="$(ip -4 -o addr show dev "$IFACE" 2>/dev/null | sed -n 's/.*inet \([0-9.]*\).*/\1/p' | head -1)"
    PC_MAC="$(cat "/sys/class/net/${IFACE}/address" 2>/dev/null || echo '')"
    [ -n "${PC_MAC:-}" ] || die "could not read the MAC address of interface ${IFACE}"
    log "Network: interface=${IFACE} ip=${PC_IP:-?} mac=${PC_MAC}"
}

# Wake-on-LAN: force WakeOnLan=magic on the wired interface (survives reboots).
setup_wol() {
    local link iface_mac="$1"
    [ -d /sys/class/net ] || return 0
    # Find the wired interface matching the detected MAC (or the detected one).
    link="/etc/systemd/network/50-wol.link"
    log "Wake-on-LAN"
    if [ "$DRY_RUN" = 0 ]; then
        run install -d /etc/systemd/network
        cat > "$link" <<EOF
[Match]
MACAddress=${iface_mac}

[Link]
NamePolicy=kernel database onboard slot path
MACAddressPolicy=persistent
WakeOnLan=magic
EOF
        run udevadm control --reload || true
        # Also apply it right now: the .link file only takes effect on the next
        # device probe (i.e. usually at reboot).
        if have ethtool; then
            run ethtool -s "$IFACE" wol g || warn "could not enable WoL now; it will apply on reboot"
        fi
    else
        printf '    [dry-run] write %s (WakeOnLan=magic for %s)\n' "$link" "$iface_mac"
    fi
    ok "WakeOnLan=magic -> ${link}"
}

# --- root action helpers -----------------------------------------------------
as_llm() {  # run a command as the llm account with a correct runtime dir
    local uid gid; uid="$(id -u "$LLM_USER")"; gid="$(id -g "$LLM_USER")"
    # Bluefin has no "runuser"; "setpriv" breaks the loginuid so podman resolves
    # the wrong subuid range. A transient systemd unit gives correct loginuid/env.
    if have systemd-run; then
        run systemd-run --collect --wait --pipe --quiet --uid="$uid" --gid="$gid" \
            --setenv=HOME="$LLM_HOME" \
            --setenv=XDG_RUNTIME_DIR="/run/user/$uid" \
            --setenv=DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$uid/bus" \
            "$@"
    else
        run su -l "$LLM_USER" -s /bin/bash -c "$(printf '%q ' "$@")"
    fi
}

ensure_account() {
    log "Service account '${LLM_USER}'"
    if id "$LLM_USER" >/dev/null 2>&1; then
        ok "already present"
    else
        run useradd -m -s /bin/bash "$LLM_USER"
        ok "created"
    fi
    run loginctl enable-linger "$LLM_USER"
    run systemctl start "user@$(id -u "$LLM_USER").service" || true
    if [ "$DRY_RUN" = 0 ]; then
        local uid; uid="$(id -u "$LLM_USER")"
        for _ in $(seq 1 20); do [ -d "/run/user/$uid" ] && break; sleep 0.5; done
        [ -d "/run/user/$uid" ] || die "runtime dir for '${LLM_USER}' is missing"
    fi
}

deploy_files() {
    log "Deploying configuration and Quadlets"
    run install -d -o "$LLM_USER" -g "$LLM_USER" "$UNIT_DIR" "$CFG_DIR"
    run install -m 0600 -o "$LLM_USER" -g "$LLM_USER" "$SELF/config/mooch.env" "$CFG_DIR/mooch.env"
    run install -m 0644 -o "$LLM_USER" -g "$LLM_USER" "$SELF"/quadlet/*.container "$UNIT_DIR"/
    # The build context must be readable by the 'llm' account (the human home may
    # be 0700 and 'llm' must NOT read it): copy the sources into ~llm instead.
    local build_dir="$CFG_DIR/build"
    run install -d -o "$LLM_USER" -g "$LLM_USER" "$build_dir/controller" "$build_dir/llm"
    run install -m 0644 -o "$LLM_USER" -g "$LLM_USER" \
        "$SELF/controller/Containerfile" "$SELF/controller/controller.py" "$build_dir/controller/"
    run install -m 0644 -o "$LLM_USER" -g "$LLM_USER" \
        "$SELF/llm/Containerfile" "$SELF/llm/supervise.sh" "$build_dir/llm/"
    ok "config -> $CFG_DIR/mooch.env, Quadlets -> $UNIT_DIR"
}

build_images() {
    log "Building the two images (Strata image: ${STRATA_IMAGE})"
    local build_dir="$CFG_DIR/build"
    spin "building the controller image" \
        as_llm podman build -t localhost/llm-controller:latest "$build_dir/controller"
    spin "building the LLM image (Strata — a few hundred MB, cached next time)" \
        as_llm podman build --build-arg "STRATA_IMAGE=${STRATA_IMAGE}" \
            -t localhost/llm-strata:latest "$build_dir/llm"
    ok "both images are ready"
}

install_polkit_rule() {
    if [ "$POWEROFF_BACKEND" = "none" ]; then
        log "Poweroff backend: none (idle power-off disabled)"
        return 0
    fi
    log "Poweroff grant for the '${LLM_USER}' account (backend: polkit)"
    if [ -d /etc/polkit-1/rules.d ]; then
        run install -m 0644 "$SELF/polkit/$POLKIT_RULE_NAME" "$POLKIT_RULE"
        ok "$POLKIT_RULE"
        # Remove the legacy rule name if a previous version used it.
        [ -e "$LEGACY_POLKIT_RULE" ] && run rm -f "$LEGACY_POLKIT_RULE" || true
    else
        warn "polkit not found on this system. Idle power-off needs a grant:"
        warn "  install polkit, or re-run with --poweroff-backend=none (no auto power-off)."
    fi
}

start_services() {
    log "Starting user services"
    as_llm systemctl --user daemon-reload
    as_llm systemctl --user reset-failed llm-controller.service 2>/dev/null || true
    # RESTART (not start): required to pick up a rebuilt image.
    as_llm systemctl --user restart llm-controller.service llm.service || true
    if [ "$DRY_RUN" = 0 ]; then
        sleep 4
        local srv="${LLM_USER}@.host"
        systemctl --user -M "$srv" is-active llm-controller.service >/dev/null 2>&1 \
            && ok "llm-controller.service: active" \
            || warn "llm-controller.service: NOT active (journalctl _SYSTEMD_USER_UNIT=llm-controller.service)"
        curl -fsS -m3 "http://127.0.0.1:${PROXY_PORT}/health" >/dev/null 2>&1 \
            && ok ":${PROXY_PORT}/health: ok" \
            || warn ":${PROXY_PORT}/health: not responding yet (the LLM loads on first request)"
    fi
}

# --- runtime settings: written into the shared dir, no root needed later ------
apply_setting() {  # $1=KEY $2=VALUE  (idempotent rewrite of one key)
    local key="$1" val="$2" file="$SHARED_DIR/settings.conf" tmp
    [ -e "$file" ] || : > "$file"
    tmp="$(mktemp)"
    grep -v "^${key}=" "$file" > "$tmp" 2>/dev/null || true
    { cat "$tmp"; printf '%s=%s\n' "$key" "$val"; } > "$file"
    rm -f "$tmp"
    chgrp "$LLM_GROUP" "$file" 2>/dev/null || true
    chmod 0664 "$file" 2>/dev/null || true
}

ask_settings() {
    # Ask the one install-time question. Works even with "curl | bash" thanks to
    # /dev/tty; falls back to the current/default value when there is no terminal.
    [ "$DRY_RUN" = 1 ] && return 0
    local current default ans
    current="$(sed -n 's/^IDLE_TIMEOUT=//p' "$SHARED_DIR/settings.conf" 2>/dev/null | head -1)"
    default="${current:-60}"
    if [ -c /dev/tty ] && ( : < /dev/tty ) 2>/dev/null; then
        printf '\n  %sOne question:%s after how many seconds of inactivity (nobody\n' "$C_CYAN" "$C_OFF" > /dev/tty
        printf '  logged in) should the gaming PC power itself off?  [%s; 0 = never] ' "$default" > /dev/tty
        read -r ans < /dev/tty || ans=""
    else
        warn "no terminal to ask on - keeping ${default}s (change later: mooch set idle <N>)"
        ans=""
    fi
    case "$ans" in
        '')       ans="$default" ;;
        *[!0-9]*) warn "not a whole number - keeping ${default}s"; ans="$default" ;;
    esac
    IDLE_TIMEOUT_ARG="$ans"
    ok "idle power-off after ${ans}s  (change later: mooch set idle <seconds>)"
}

# --- carry over a previous (differently-named) install ------------------------
migrate_legacy() {
    log "Checking for a previous install to carry over"
    if [ -d /var/lib/llm-headless ] && [ ! -e "$SHARED_DIR" ]; then
        run mv /var/lib/llm-headless "$SHARED_DIR"
        ok "carried over /var/lib/llm-headless -> $SHARED_DIR"
    fi
    local oldcfg="$LLM_HOME/.config/llm-headless"
    if [ -d "$oldcfg" ] && [ ! -e "$CFG_DIR" ]; then
        run mv "$oldcfg" "$CFG_DIR"
        ok "carried over the old config directory"
    fi
    run rm -f /usr/local/bin/llm-headless-admin
    run rm -rf /usr/local/lib/llm-headless
    run rm -f /etc/polkit-1/rules.d/50-llm-headless.rules
    if [ -n "$CALLER" ] && [ "$CALLER" != root ]; then
        local home; home="$(getent passwd "$CALLER" | cut -d: -f6)"
        if [ -n "$home" ]; then
            run rm -f "$home/.local/bin/llm-models" "$home/.local/bin/llm-headless" \
                      "$home/.local/bin/llm-headless-panel" \
                      "$home/.local/share/applications/llm-headless.desktop"
        fi
    fi
    if getent group llm-headless >/dev/null 2>&1; then
        run gpasswd -d "$CALLER" llm-headless 2>/dev/null || true
        run groupdel llm-headless 2>/dev/null || true
        ok "removed the old 'llm-headless' group"
    fi
}

# --- shared control dir: lets the human user manage models with NO root -------
ensure_share() {
    log "Shared control dir (models without root)"
    getent group "$LLM_GROUP" >/dev/null 2>&1 || run groupadd -r "$LLM_GROUP"
    if [ -n "$CALLER" ] && [ "$CALLER" != root ]; then
        run usermod -aG "$LLM_GROUP" "$CALLER"
    fi
    run install -d -m 2770 -o "$LLM_USER" -g "$LLM_GROUP" "$SHARED_DIR"
    if [ ! -e "$SHARED_DIR/models.conf" ]; then
        run install -m 0664 -o "$LLM_USER" -g "$LLM_GROUP" "$SELF/config/models.conf" "$SHARED_DIR/models.conf"
    fi
    [ -e "$SHARED_DIR/known.list" ] || run touch "$SHARED_DIR/known.list"
    run chgrp "$LLM_GROUP" "$SHARED_DIR/known.list" 2>/dev/null || true
    run chmod 0664 "$SHARED_DIR/known.list" 2>/dev/null || true
    # Seed the known list with the current model so the catalogue is never empty.
    if [ "$DRY_RUN" = 0 ] && [ ! -s "$SHARED_DIR/known.list" ] && [ -r "$SHARED_DIR/models.conf" ]; then
        fam="$(sed -n 's/^FAMILY=//p' "$SHARED_DIR/models.conf" | head -1)"
        mod="$(sed -n 's/^MODEL=//p'  "$SHARED_DIR/models.conf" | head -1)"
        if [ -n "$fam" ] && [ -n "$mod" ]; then
            printf '%s\n' "$fam/$mod" > "$SHARED_DIR/known.list"
            chgrp "$LLM_GROUP" "$SHARED_DIR/known.list" 2>/dev/null || true
            chmod 0664 "$SHARED_DIR/known.list" 2>/dev/null || true
        fi
    fi
    # Runtime settings (editable without root; the install-time answer lands here).
    if [ ! -e "$SHARED_DIR/settings.conf" ]; then
        run install -m 0664 -o "$LLM_USER" -g "$LLM_GROUP" "$SELF/config/settings.conf" "$SHARED_DIR/settings.conf"
    fi
    run chgrp "$LLM_GROUP" "$SHARED_DIR/settings.conf" 2>/dev/null || true
    run chmod 0664 "$SHARED_DIR/settings.conf" 2>/dev/null || true
    if [ -n "$IDLE_TIMEOUT_ARG" ] && [ "$DRY_RUN" = 0 ]; then
        apply_setting IDLE_TIMEOUT "$IDLE_TIMEOUT_ARG"
        ok "idle timeout set to ${IDLE_TIMEOUT_ARG}s"
    fi
    # Model store. It lives inside the shared dir (mounted at /data in the
    # container) so the "mooch" group can list and delete models with no root.
    run install -d -m 2770 -o "$LLM_USER" -g "$LLM_GROUP" "$DATA_DIR"
    if [ "$DRY_RUN" = 0 ] && [ -d "$LEGACY_DATA_DIR" ] && [ -z "$(ls -A "$DATA_DIR" 2>/dev/null)" ]; then
        printf '    moving the model store into %s (one time)\n' "$DATA_DIR"
        rmdir "$DATA_DIR" 2>/dev/null || true
        mv "$LEGACY_DATA_DIR" "$DATA_DIR"
    fi
    # Keep it group-manageable — including anything the engine wrote before the
    # container's umask was set. Idempotent.
    if [ "$DRY_RUN" = 0 ] && [ -d "$DATA_DIR" ]; then
        chgrp -R "$LLM_GROUP" "$DATA_DIR" 2>/dev/null || true
        chmod -R g+rwX "$DATA_DIR" 2>/dev/null || true
        chmod g+s "$DATA_DIR" 2>/dev/null || true
        ok "model store -> $DATA_DIR ($(du -sh "$DATA_DIR" 2>/dev/null | cut -f1))"
    fi
    # Drop the legacy flag dir from older versions.
    [ -e "$LLM_HOME/.llm-ctrl" ] && run rm -rf "$LLM_HOME/.llm-ctrl" || true
    ok "$SHARED_DIR (group ${LLM_GROUP}${CALLER:+, ${CALLER} added})"
}

# --- privileged helper + uninstaller (root-owned, used by pkexec) -------------
install_admin() {
    log "Privileged helper (pkexec) + uninstaller"
    run install -D -m 0755 "$SELF/admin/mooch-admin" /usr/local/bin/mooch-admin
    run install -D -m 0755 "$SELF/uninstall.sh" /usr/local/lib/mooch/uninstall.sh
    ok "/usr/local/bin/mooch-admin"
}

# --- per-user tools: CLI + GUI in ~/.local (no root, immutable-friendly) ------
install_user_tools() {
    if [ -z "$CALLER" ] || [ "$CALLER" = root ]; then
        warn "no SUDO_USER detected: skipping the per-user CLI/GUI"
        return 0
    fi
    local home; home="$(getent passwd "$CALLER" | cut -d: -f6)"
    if [ -z "$home" ] || [ ! -d "$home" ]; then
        warn "home of '$CALLER' not found: skipping the per-user CLI/GUI"
        return 0
    fi
    log "Per-user tools for ${CALLER} (no root)"
    run install -d -o "$CALLER" -g "$CALLER" "$home/.local/bin"
    run install -m 0755 -o "$CALLER" -g "$CALLER" "$SELF/cli/mooch" "$home/.local/bin/"
    # An older version shipped a GUI desktop entry: remove it if present.
    if [ -e "$home/.local/share/applications/mooch.desktop" ]; then
        run rm -f "$home/.local/share/applications/mooch.desktop"
    fi
    ok "mooch -> ${home}/.local/bin"
}

# --- read a few values from the shipped config (used for the prompt) ---------
read_config() {
    PROXY_PORT="$(sed -n 's/^PROXY_PORT=//p'    "$SELF/config/mooch.env" | head -1)"
    IDLE_TIMEOUT="$(sed -n 's/^IDLE_TIMEOUT=//p' "$SELF/config/mooch.env" | head -1)"
    CLIENT_API_KEY="$(sed -n 's/^CLIENT_API_KEY=//p' "$SELF/config/mooch.env" | head -1)"
    PROXY_PORT="${PROXY_PORT:-8081}"
    IDLE_TIMEOUT="${IDLE_TIMEOUT:-60}"
    log "API port ${PROXY_PORT}, idle timeout ${IDLE_TIMEOUT}s$( [ -n "$CLIENT_API_KEY" ] && echo ', token required')"
}

# --- the final, copy/paste prompt for the remote Hermes ----------------------
print_remote_prompt() {
    local api="http://${PC_IP}:${PROXY_PORT}"
    local auth="(none - access limited by the IP allowlist)"
    [ -n "${CLIENT_API_KEY:-}" ] && auth="Authorization: Bearer <the CLIENT_API_KEY value from mooch.env>"

    cat <<EOF

================================================================================
  DONE. ONE LAST STEP: CONNECT THE HERMES ON YOUR MINI-PC
================================================================================
Copy EVERYTHING between the dashed lines and paste it into the Hermes Agent you
self-host on your always-on mini-PC (the one that should use this PC's LLM). It
contains everything that agent needs to configure itself — no handshake, no
further questions. It also works for any OpenAI-compatible client; adapt freely.

--------------------------------------------------------------------------------
SETUP TASK — connect me to the on-demand local LLM on the LAN.

Target machine ("the PC"):
  LAN IP           : ${PC_IP}
  MAC address      : ${PC_MAC}    (for Wake-on-LAN)
  API entry        : ${api}
  Auth             : ${auth}
  Model list       : GET ${api}/models         (active + known + state)
  Choose a model   : POST ${api}/models/select   {"family":"qwen","model":"IQ3_XXS"}
  OpenAI endpoints : ${api}/v1/...

How it behaves (please respect this design):
  * The PC is normally OFF to save power. Wake it by sending a Wake-on-LAN magic
    packet to UDP broadcast 255.255.255.255:9 using the MAC above, then wait.
  * GET /health returns 200 "ok" as soon as the controller is up.
  * GET /v1/models returns 200 when the LLM is ready; 503 while it is still
    loading (keep retrying until your timeout).
  * Response header "X-LLM-State":
      - "free" : no human on the PC — the LLM is loading or serving.
      - "busy" : a human is logged in — the LLM has been cut for this boot;
                 STOP retrying (a 503 is expected until the PC is rebooted).
  * Every request under /v1/* rearms a ${IDLE_TIMEOUT} s idle timer.
    GET /health does NOT rearm it — use it for liveness only, never in a loop.
  * If nobody is logged in and no request arrives for ${IDLE_TIMEOUT} s, the PC
    powers itself off. That is intended: do not poll to keep it awake.
  * The PC NEVER calls back. There is no handshake and no state exchange.

What I want you to do:
  1. Configure your local LLM provider/orchestrator so the local model points at
     ${api}/v1 (OpenAI-compatible), model id as reported by GET /v1/models.
  2. Implement on-demand wake: if /health is unreachable, send the WoL packet,
     wait for /health, then poll /v1/models until 200 (or your timeout => give up).
  3. If you get "X-LLM-State: busy" (or a 503), stop and report that the PC is in
     human use; do NOT retry in a loop.
  4. Fetch GET /models and let me choose among the models it returns; apply my
     choice with POST /models/select {"family":...,"model":...}.
  5. Do not implement any handshake or periodic state exchange with the PC.
--------------------------------------------------------------------------------

EOF
}

# =============================================================================
main() {
    parse_args "$@"
    [ "$DRY_RUN" = 1 ] || [ "$(id -u)" = 0 ] || die "run me with sudo"
    banner
    intro
    log "MOOCH ${VERSION}"
    detect_distro
    check_prereqs
    detect_gpu
    detect_network
    read_config
    setup_wol "$PC_MAC"

    if [ "$DRY_RUN" = 1 ]; then
        log "Dry run: no changes made."
        print_remote_prompt
        return 0
    fi

    ensure_account
    migrate_legacy
    ask_settings
    ensure_share
    deploy_files
    build_images
    install_polkit_rule
    start_services
    install_admin
    install_user_tools

    cat <<EOF

${C_GREEN}  +-------------------------------------------------------------+${C_OFF}
${C_GREEN}  |   All set. Your on-demand AI server is ready.               |${C_OFF}
${C_GREEN}  +-------------------------------------------------------------+${C_OFF}

  ${C_CYAN}Try it:${C_OFF}
    mooch pull <family>/<model>   pick a model - no root, downloads on first start
    mooch status                  see what is running
    mooch ls                      what is stored on disk, and how much it weighs
    mooch rm <name>               delete a stored model (no root)
    mooch config                  show settings;  mooch set idle <s>  to change them
    mooch restart                 restart the LLM and controller
    mooch uninstall               remove MOOCH from this PC

  Logs      : journalctl --user -M ${LLM_USER}@ -u llm-controller -f
  Config    : ${CFG_DIR}/mooch.env
  Uninstall : mooch uninstall   (or: sudo ${SELF}/uninstall.sh)

EOF
    print_remote_prompt
}

main "$@"
