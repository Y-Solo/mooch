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
# A failure must never be silent: with -E the ERR trap applies inside functions
# too, and $LINENO names the line that gave up. It is single-quoted (with double
# quotes it would expand at definition time and report the trap's own line), and
# it stays quiet inside a subshell, where bash fires ERR for the same failure a
# second time.
set -E
trap 'rc=$?; if [ "$rc" != 0 ] && [ "${BASH_SUBSHELL:-0}" = 0 ]; then printf "\n!! stopped at line %s (exit %s).\n   Nothing is half-installed: re-running this installer is safe.\n" "$LINENO" "$rc" >&2; fi' ERR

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
CALLER="${SUDO_USER:-}"
POLKIT_RULE_NAME="50-mooch.rules"
POLKIT_RULE="/etc/polkit-1/rules.d/$POLKIT_RULE_NAME"

ENGINE="llamacpp"           # which engine the LLM session runs (engines/<name>.conf)
ENGINE_ARG_SET=0            # 1 when --engine was passed (then the engine is not asked)
ENGINE_REF_ARG=""           # --engine-ref: override the source ref of a built engine
ENGINE_REF=""               # the engine's resolved, PINNED image (set in build_images)
ENGINE_IMAGE=""             # explicit image override (--engine-image)
GPU_FLAVOR_KEY="FLAVOR_DEFAULT"
CUDA_ARCH="89"
POWEROFF_BACKEND="auto"     # auto | polkit | none
IDLE_TIMEOUT_ARG=""         # seconds idle before power-off (empty = keep default / ask)
DRY_RUN=0

# --- output helpers ----------------------------------------------------------
# Colour only on a real terminal, and honour NO_COLOR (https://no-color.org).
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
    # ANSI-C quoting ($'...') is required here. With plain quotes the variable holds
    # the six characters \033[1;36m, and `printf %s` never reinterprets escapes in
    # an argument — the terminal then shows the codes as literal text instead of
    # colours.
    C_CYAN=$'\033[1;36m'; C_GREEN=$'\033[1;32m'; C_YELLOW=$'\033[1;33m'
    C_RED=$'\033[1;31m'; C_BLUE=$'\033[1;34m'; C_DIM=$'\033[2m'; C_OFF=$'\033[0m'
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

  Along the way it will ask you two things: which engine the AI runs (the list is
  read from engines/, one file per engine), and after how long of inactivity the
  PC should power itself off. Both can be changed later, without root.
TXT
    printf '\n'
}

spin() {  # spin "message" -- command args...   (quiet on a terminal, shows on failure)
    local msg="$1"; shift
    if [ "$DRY_RUN" = 1 ] || [ ! -t 1 ]; then
        local r=0; run "$@" || r=$?; return "$r"
    fi
    local out; out="$(mktemp)"
    "$@" >"$out" 2>&1 &
    local pid=$! i=0 frames='⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏'
    # The elapsed seconds matter: a build that compiles for twenty minutes must
    # not look like a hang.
    while kill -0 "$pid" 2>/dev/null; do
        printf '\r    %s %s  %ss' "${frames:i%10:1}" "$msg" "$((i/10))"
        i=$((i+1)); sleep 0.1
    done
    # 'wait' hands back the CHILD's status. It must not abort the script here:
    # under 'set -e' a failed command would end the run on this very line and the
    # diagnostics below - the whole point of spin() - would never print.
    local rc=0
    wait "$pid" || rc=$?
    printf '\r\033[K'
    if [ "$rc" -ne 0 ]; then
        warn "$msg — failed (exit $rc)"
        sed 's/^/      /' "$out" | tail -30
        warn "the full output is kept in: $out"
    else
        rm -f "$out"
    fi
    return "$rc"
}

usage() {
    cat <<'EOF'
MOOCH installer (must run as root).

Usage: sudo ./install.sh [options]

Options:
  --engine NAME          Which engine the LLM session runs: a file engines/NAME.conf
                         (the shipped ones live in engines/). Default: llamacpp
  --engine-ref REF       Override the source ref of an engine MOOCH builds from
                         source (a tag, or 'latest')
  --engine-image TAG     Override the resolved engine image (default: from the GPU)
  --poweroff-backend B   auto (default) | polkit | none
  --dry-run              Detect everything and print the setup prompt, change nothing
  -h, --help             This help

The installer asks two questions: which engine the AI runs, and after how long of
inactivity the PC should power itself off. Pass --engine to skip the first. Both
can be changed later, without root:  mooch set engine <name> / mooch set idle <s>

Examples:
  sudo ./install.sh
  sudo ./install.sh --dry-run
EOF
}

# --- argument parsing --------------------------------------------------------
parse_args() {
    while [ $# -gt 0 ]; do
        case "$1" in
            --engine) ENGINE="${2:-}"; ENGINE_ARG_SET=1; shift 2 ;;
            --engine=*) ENGINE="${1#*=}"; ENGINE_ARG_SET=1; shift ;;
            --engine-ref) ENGINE_REF_ARG="${2:-}"; shift 2 ;;
            --engine-ref=*) ENGINE_REF_ARG="${1#*=}"; shift ;;
            --engine-image) ENGINE_IMAGE="${2:-}"; shift 2 ;;
            --engine-image=*) ENGINE_IMAGE="${1#*=}"; shift ;;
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
    v="$(podman --version 2>/dev/null | awk '{print $3}' || true)"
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
    ok "podman $(podman --version 2>/dev/null | awk '{print $3}' || true)"
    have newuidmap || warn "newuidmap (uidmap) missing -> rootless podman may fail. Install: $(pkg_hint uidmap)"
    have fuse-overlayfs || warn "fuse-overlayfs missing (optional). Install: $(pkg_hint fuse-overlayfs)"
    if ! have pasta && ! have slirp4netns; then
        warn "neither pasta nor slirp4netns found (rootless networking). Install: $(pkg_hint slirp4netns)"
    fi
}

# --- engine descriptor: engines/<name>.conf ----------------------------------
engine_conf()    { echo "$SELF/engines/$ENGINE.conf"; }
engine_get()     { sed -n "s/^$1=//p" "$(engine_conf)" 2>/dev/null | head -1; }
engine_require() {
    [ -r "$(engine_conf)" ] || die "unknown engine: $ENGINE (no engines/$ENGINE.conf). Shipped: $(ls "$SELF/engines" 2>/dev/null | sed -n 's/\.conf$//p' | tr '\n' ' ')"
}

# --- the engine question -----------------------------------------------------
# Which engine the always-on session runs is a real choice with trade-offs, so it
# is ASKED at install time rather than left to a flag - the same rule as the idle
# delay: the person installing is the one who can answer it. --engine still
# overrides it for unattended installs, and the answer can be changed later with
# 'mooch set engine <name>' (no root). Each engine describes itself, so the menu
# is built from engines/*.conf - adding an engine adds its line here, no code.
ask_engine() {
    [ "$DRY_RUN" = 1 ] && return 0
    [ "$ENGINE_ARG_SET" = 1 ] && { ok "engine (from --engine): ${ENGINE}"; return 0; }
    local names n ordered="" i=0 ans title gist j m
    names="$(ls "$SELF"/engines/*.conf 2>/dev/null | sed -n 's#.*/##; s#\.conf$##p' | tr '\n' ' ' || true)"
    [ -n "${names// /}" ] || return 0
    # Show the current default first, so "press Enter" picks the recommended one.
    for n in $names; do [ "$n" = "$ENGINE" ] && ordered="$ordered $n"; done
    for n in $names; do [ "$n" = "$ENGINE" ] || ordered="$ordered $n"; done
    names="${ordered# }"
    if [ -c /dev/tty ] && ( : < /dev/tty ) 2>/dev/null; then
        printf '\n  %sWhich engine should the always-on session run?%s\n' "$C_CYAN" "$C_OFF" > /dev/tty
        for n in $names; do
            i=$((i+1))
            gist="$(sed -n 's/^GIST=//p' "$SELF/engines/$n.conf" 2>/dev/null | head -1 || true)"
            [ -n "$gist" ] || gist="$(sed -n 's/^TITLE=//p' "$SELF/engines/$n.conf" 2>/dev/null | head -1 || true)"
            printf '    %s%d)%s %-11s %s\n' "$C_CYAN" "$i" "$C_OFF" "$n" "$gist" > /dev/tty
        done
        printf '  choice [number or name; Enter = %s] ' "$ENGINE" > /dev/tty
        read -r ans < /dev/tty || ans=""
        ans="${ans:-$ENGINE}"
        case "$ans" in
            *[!0-9]*) : ;;                     # a name (or empty, already defaulted)
            *) j=0; for m in $names; do j=$((j+1)); [ "$j" = "$ans" ] && ans="$m"; done ;;
        esac
        if [ -r "$SELF/engines/$ans.conf" ]; then
            ENGINE="$ans"
        else
            warn "unknown engine '$ans' - keeping '${ENGINE}'"
        fi
    else
        warn "no terminal to ask on - keeping engine '${ENGINE}' (change later: mooch set engine <name>)"
    fi
    ok "engine -> ${ENGINE}  (change later: mooch set engine <name>)"
}

# --- the engine's source ref: a pin, or 'latest' -----------------------------
# A descriptor may pin an exact tag (a reproducible install) or ask for the
# newest release with BUILD_REF=latest. 'latest' is resolved HERE, at build time,
# to a concrete release tag - GitHub's releases/latest excludes prereleases and
# drafts - and the tag AND the commit it resolved to are printed and recorded in
# <shared>/engines/<name>.built. So the version is chosen at install rather than
# frozen in the repo, but you can still see exactly what you built. --engine-ref
# overrides both. An unreachable API is a hard stop, never a silent fallback:
# better to stop than to build a version you did not choose.
RESOLVED_REF=""
resolve_build_ref() {  # $1 = the ref from the descriptor (or from --engine-ref)
    local ref="$1" repo tag
    case "$ref" in
        latest|LATEST) : ;;
        *) RESOLVED_REF="$ref"; return 0 ;;
    esac
    repo="$(engine_get BUILD_REPO)"
    [ -n "$repo" ] || die "engine '$ENGINE' asks for 'latest' but its descriptor has no BUILD_REPO"
    have curl || die "'latest' needs curl to ask GitHub for the newest release of $repo"
    tag="$(curl -fsSL -m 20 -H 'Accept: application/vnd.github+json' \
            "https://api.github.com/repos/$repo/releases/latest" 2>/dev/null \
            | sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1 || true)"
    [ -n "$tag" ] || die "could not read the newest release of $repo (offline, or rate-limited). Pin an exact BUILD_REF, or pass --engine-ref <tag>."
    RESOLVED_REF="$tag"
}

# --- GPU detection -> the engine's image flavor ------------------------------
detect_gpu() {
    log "Detecting GPU"
    local drv gfx drv_major
    GPU_FLAVOR_KEY="FLAVOR_DEFAULT"
    CUDA_ARCH="89"
    if have nvidia-smi && nvidia-smi -L >/dev/null 2>&1; then
        drv="$(nvidia-smi --query-gpu=driver_version --format=csv,noheader 2>/dev/null | head -1 | tr -d ' ' || true)"
        drv_major="${drv%%.*}"
        if [ "${drv_major:-0}" -ge 580 ]; then GPU_FLAVOR_KEY="FLAVOR_NVIDIA_580"; else GPU_FLAVOR_KEY="FLAVOR_NVIDIA"; fi
        CUDA_ARCH="$(nvidia-smi --query-gpu=compute_cap --format=csv,noheader 2>/dev/null | head -1 | tr -d ' .' || true)"
        CUDA_ARCH="${CUDA_ARCH:-89}"
        ok "NVIDIA driver ${drv} (compute capability ${CUDA_ARCH})"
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
        gfx="$(rocminfo 2>/dev/null | grep -oE 'gfx[0-9]+' | head -1 || true)"
        case "$gfx" in
            gfx120*) GPU_FLAVOR_KEY="FLAVOR_AMD_RDNA4" ;;
            gfx115*) GPU_FLAVOR_KEY="FLAVOR_AMD_STRIX" ;;
            gfx11*)  GPU_FLAVOR_KEY="FLAVOR_AMD_RDNA3" ;;
            *)       GPU_FLAVOR_KEY="FLAVOR_AMD" ;;
        esac
        ok "AMD GPU detected (${gfx:-unknown})"
    elif ls /dev/dri >/dev/null 2>&1; then
        GPU_FLAVOR_KEY="FLAVOR_INTEL"
        warn "Intel or unknown GPU detected -> flavor FLAVOR_INTEL."
    else
        warn "No supported GPU detected; the engine's default flavor will be used."
    fi
}

# The engine's resolved, PINNED image ref for this GPU ("" when it must be built).
resolve_engine_image() {
    local img flavor digest
    if [ -n "$ENGINE_IMAGE" ]; then printf '%s' "$ENGINE_IMAGE"; return 0; fi
    img="$(engine_get IMAGE)"
    [ -n "$img" ] || return 0
    flavor="$(engine_get "$GPU_FLAVOR_KEY")"; flavor="${flavor:-$(engine_get FLAVOR_DEFAULT)}"
    digest="$(engine_get "DIGEST_$flavor")"
    img="${img//\{flavor\}/$flavor}"
    img="${img//\{digest\}/$digest}"
    img="${img%@}"
    printf '%s' "$img"
}

# --- network detection (real IP + MAC for the remote prompt / WoL) -----------
detect_network() {
    IFACE="$(ip -o route get 1.1.1.1 2>/dev/null | sed -n 's/.*dev \([^ ]*\).*/\1/p' | head -1 || true)"
    [ -n "${IFACE:-}" ] || IFACE="$(ls /sys/class/net | grep -vE '^lo$' | head -1 || true)"
    PC_IP="$(ip -4 -o addr show dev "$IFACE" 2>/dev/null | sed -n 's/.*inet \([0-9.]*\).*/\1/p' | head -1 || true)"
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
    # The engine descriptors: one file per engine, read by the CLI (as the human)
    # AND by the supervisor (as the llm account, through /ctrl). Adding an engine
    # is dropping a file here - no code change.
    run install -d -m 2775 -o "$LLM_USER" -g "$LLM_GROUP" "$SHARED_DIR/engines"
    run install -m 0664 -o "$LLM_USER" -g "$LLM_GROUP" "$SELF"/engines/*.conf "$SHARED_DIR/engines/"
    # A shared folder for GGUF files: any engine whose descriptor declares
    # SHARED_GGUF points at it, so one .gguf can serve several engines.
    if grep -qs '^SHARED_GGUF=' "$SELF"/engines/*.conf; then
        run install -d -m 2775 -o "$LLM_USER" -g "$LLM_GROUP" "$DATA_DIR/gguf"
    fi
    ok "config -> $CFG_DIR/mooch.env, Quadlets -> $UNIT_DIR, engines -> $SHARED_DIR/engines"
}

build_images() {
    log "Building the images (engine: ${ENGINE})"
    local build_dir="$CFG_DIR/build"
    spin "building the controller image" \
        as_llm podman build -t localhost/llm-controller:latest "$build_dir/controller"

    ENGINE_REF="$(resolve_engine_image)"
    if [ -z "$ENGINE_REF" ]; then
        # No prebuilt image: build the engine from its source, then wrap it.
        # The ref is either an exact tag (a reproducible install) or 'latest',
        # which is resolved to a concrete release tag right here.
        local url ref df src built prev
        url="$(engine_get BUILD_URL)"
        resolve_build_ref "${ENGINE_REF_ARG:-$(engine_get BUILD_REF)}"
        ref="$RESOLVED_REF"
        df="$(engine_get BUILD_DOCKERFILE)"; df="${df:-Dockerfile}"
        [ -n "$url" ] || die "engine '$ENGINE' has neither IMAGE nor BUILD_URL in its descriptor"
        src="$build_dir/engine-src"
        built="$SHARED_DIR/engines/$ENGINE.built"
        run install -d -o "$LLM_USER" -g "$LLM_USER" "$build_dir"
        # Re-clone only when the resolved ref changed: re-running the installer
        # must MOVE the engine forward, not silently reuse the old source tree.
        prev=""; [ -e "$built" ] && prev="$(sed -n 's/^ref=//p' "$built" 2>/dev/null | head -1)"
        if [ -d "$src/.git" ] && [ "$prev" = "$ref" ]; then
            ok "engine source already at ${ref} (nothing to fetch)"
        else
            if [ -d "$src" ]; then run rm -rf "$src"; fi
            spin "fetching $url (${ref})" \
                as_llm git clone --depth 1 ${ref:+--branch "$ref"} "$url" "$src"
        fi
        # BUILD_ARGS is a LIST of build arguments: an engine may need several
        # (CUDA_ARCHITECTURES, the commit it is built from, a base image...).
        # Each becomes its OWN --build-arg, and {commit} is the commit we cloned.
        local commit a rec; local -a bargs=()
        # Read the commit AS THE llm ACCOUNT: it owns the clone, and git refuses to
        # work on a repository owned by somebody else ("dubious ownership"). The
        # 2>/dev/null we used to have hid that, and STRATA_COMMIT=unknown then made
        # the upstream Dockerfile fail minutes into the build with no reason shown.
        commit="$(as_llm git -C "$src" rev-parse HEAD 2>/dev/null || true)"
        [ -n "$commit" ] || die "cannot read the commit of the engine source in $src (the image records it, and 'unknown' is refused upstream)"
        for a in $(engine_get BUILD_ARGS); do
            a="${a//\{cuda_arch\}/$CUDA_ARCH}"; a="${a//\{commit\}/$commit}"
            bargs+=(--build-arg "$a")
        done
        spin "building the '$ENGINE' engine image (it compiles the engine: this takes a while)" \
            as_llm podman build -f "$src/$df" "${bargs[@]+"${bargs[@]}"}" \
                -t "localhost/engine-$ENGINE:latest" "$src"
        ENGINE_REF="localhost/engine-$ENGINE:latest"
        # A second, tiny build on top: some images ship everything the ENGINE
        # needs to serve but not what its own setup needs to install itself.
        # PolyStrata is one - no python3, and its private Python has no usable
        # pip - and the packages it wants are in the descriptor, so another
        # engine with the same need is a line there, not another Dockerfile.
        local pkgs; pkgs="$(engine_get BUILD_PACKAGES)"
        if [ -n "$pkgs" ]; then
            spin "adding to the '$ENGINE' image: $pkgs" \
                as_llm podman build -f "$SELF/engines/extra-packages.Containerfile" \
                    --build-arg "ENGINE_IMAGE=$ENGINE_REF" \
                    --build-arg "BUILD_PACKAGES=$pkgs" \
                    -t "localhost/engine-$ENGINE:latest" "$SELF/engines"
        fi
        # Record what was built, group-readable: 'mooch engines' reads it to show
        # the installed version and to say when a newer release exists.
        rec="$(mktemp)"
        printf 'ref=%s\ncommit=%s\nbuilt=%s\n' \
            "$ref" "$commit" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$rec"
        run install -m 0664 -o "$LLM_USER" -g "$LLM_GROUP" "$rec" "$built"
        rm -f "$rec"
        ok "engine ${ref} (${commit:0:12})"
    else
        case "$ENGINE_REF" in
            *@sha256:*) : ;;                                        # digest-pinned: best
            *:latest)   die "engine '$ENGINE' pins a moving tag ($ENGINE_REF); fix its descriptor" ;;
        esac
    fi

    spin "building the LLM image ($ENGINE)" \
        as_llm podman build --build-arg "ENGINE_IMAGE=${ENGINE_REF}" \
            -t localhost/llm:latest "$build_dir/llm"
    ok "images ready (engine image: ${ENGINE_REF})"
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

# Set the active model in models.conf from a "<family>/<model>" reference.
# Used for the engine's DEFAULT_MODEL, so a fresh install never starts on a
# reference the chosen engine cannot resolve.
set_model_ref() {  # $1 = the reference
    local ref="$1" fam mod f tmp
    f="$SHARED_DIR/models.conf"
    [ -e "$f" ] || return 0
    fam="${ref%%/*}"; mod="${ref#*/}"; [ "$mod" = "$ref" ] && mod=""
    tmp="$(mktemp)"
    grep -vE '^(REF|FAMILY|MODEL)=' "$f" > "$tmp" 2>/dev/null || true
    { cat "$tmp"; printf 'REF=%s\nFAMILY=%s\nMODEL=%s\n' "$ref" "$fam" "$mod"; } > "$f"
    rm -f "$tmp"
}

ask_settings() {
    # Ask the one install-time question. Works even with "curl | bash" thanks to
    # /dev/tty; falls back to the current/default value when there is no terminal.
    [ "$DRY_RUN" = 1 ] && return 0
    local current="" default ans
    # The settings file may not exist yet: on a first install it is created later,
    # by ensure_share. Reading it through a pipeline means pipefail makes a missing
    # file fatal, so check for it instead of letting sed decide.
    if [ -e "$SHARED_DIR/settings.conf" ]; then
        current="$(sed -n 's/^IDLE_TIMEOUT=//p' "$SHARED_DIR/settings.conf" 2>/dev/null | head -1 || true)"
    fi
    default="${current:-60}"
    if [ -c /dev/tty ] && ( : < /dev/tty ) 2>/dev/null; then
        printf '\n  %sOne more question:%s after how many seconds of inactivity (nobody\n' "$C_CYAN" "$C_OFF" > /dev/tty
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
        # The shipped default model belongs to the default engine. On any
        # other engine that reference is refused, so start from the engine's own
        # DEFAULT_MODEL when it declares one.
        local dmodel; dmodel="$(engine_get DEFAULT_MODEL)"
        if [ -n "$dmodel" ]; then
            run set_model_ref "$dmodel"
            ok "default model for ${ENGINE}: ${dmodel}"
        fi
    fi
    # Created here (owned by the service account, group-writable) so that both the
    # controller and the human can append to it.
    [ -e "$SHARED_DIR/known.list" ] || \
        run install -m 0664 -o "$LLM_USER" -g "$LLM_GROUP" /dev/null "$SHARED_DIR/known.list"
    # Model store: inside the shared dir (mounted at /data) so the "mooch" group
    # can list and delete models with no root.
    run install -d -m 2770 -o "$LLM_USER" -g "$LLM_GROUP" "$DATA_DIR"
    if [ ! -e "$SHARED_DIR/settings.conf" ]; then
        run install -m 0664 -o "$LLM_USER" -g "$LLM_GROUP" "$SELF/config/settings.conf" "$SHARED_DIR/settings.conf"
    fi
    run chgrp "$LLM_GROUP" "$SHARED_DIR/settings.conf" 2>/dev/null || true
    run chmod 0664 "$SHARED_DIR/settings.conf" 2>/dev/null || true
    # Extra engine settings (env for the active engine), same deal: written by the
    # human, no root, and read by the supervisor - which restarts the engine when
    # it changes. See: mooch args / mooch arg.
    if [ ! -e "$SHARED_DIR/engine.env" ]; then
        run install -m 0664 -o "$LLM_USER" -g "$LLM_GROUP" "$SELF/config/engine.env" "$SHARED_DIR/engine.env"
    fi
    run chgrp "$LLM_GROUP" "$SHARED_DIR/engine.env" 2>/dev/null || true
    run chmod 0664 "$SHARED_DIR/engine.env" 2>/dev/null || true
    if [ -n "$IDLE_TIMEOUT_ARG" ] && [ "$DRY_RUN" = 0 ]; then
        apply_setting IDLE_TIMEOUT "$IDLE_TIMEOUT_ARG"
        ok "idle timeout set to ${IDLE_TIMEOUT_ARG}s"
    fi
    if [ "$DRY_RUN" = 0 ]; then
        apply_setting ENGINE "$ENGINE"
        ok "engine -> ${ENGINE}"
    fi
    ok "$SHARED_DIR (group ${LLM_GROUP}${CALLER:+, ${CALLER} added})"
}

# --- privileged helper + uninstaller (root-owned, used by pkexec) -------------
install_admin() {
    log "Privileged helper (pkexec) + uninstaller"
    run install -D -m 0755 "$SELF/admin/mooch-admin" /usr/local/bin/mooch-admin
    run install -D -m 0755 "$SELF/uninstall.sh" /usr/local/lib/mooch/uninstall.sh
    ok "/usr/local/bin/mooch-admin"
}

# --- per-user tools: CLI + the "try" Quadlet in the user's home (no root) -----
install_user_tools() {
    if [ -z "$CALLER" ] || [ "$CALLER" = root ]; then
        warn "no SUDO_USER detected: skipping the per-user CLI and the 'try' unit"
        return 0
    fi
    local home; home="$(getent passwd "$CALLER" | cut -d: -f6 || true)"
    if [ -z "$home" ] || [ ! -d "$home" ]; then
        warn "home of '$CALLER' not found: skipping the per-user CLI and the 'try' unit"
        return 0
    fi
    log "Per-user tools for ${CALLER} (no root)"
    run install -d -o "$CALLER" -g "$CALLER" "$home/.local/bin"
    run install -m 0755 -o "$CALLER" -g "$CALLER" "$SELF/cli/mooch" "$home/.local/bin/"
    ok "mooch -> ${home}/.local/bin"
    # 'mooch try' generates its own Quadlet from the engine descriptor at run
    # time (any engine), so the installer only prepares the directories and
    # clears a unit left by an older version.
    run install -d -o "$CALLER" -g "$CALLER" \
        "$home/.config/containers/systemd" "$home/.config/mooch"
    run rm -f "$home/.config/containers/systemd/mooch-try.container"
    ok "per-user dirs ready (mooch try writes its own unit)"
    # 'mooch logs' reads the llm account's journal: grant read access without root.
    if ! id -nG "$CALLER" 2>/dev/null | tr ' ' '\n' | grep -qx systemd-journal; then
        run usermod -aG systemd-journal "$CALLER" \
            || warn "could not add ${CALLER} to systemd-journal (mooch logs may need sudo)"
    fi
    ok "journal read access for ${CALLER} (systemd-journal group)"
}

# --- read a few values from the shipped config (used for the prompt) ---------
read_config() {
    [ -e "$SELF/config/mooch.env" ] || die "the package is incomplete: $SELF/config/mooch.env is missing"
    PROXY_PORT="$(sed -n 's/^PROXY_PORT=//p'    "$SELF/config/mooch.env" | head -1 || true)"
    IDLE_TIMEOUT="$(sed -n 's/^IDLE_TIMEOUT=//p' "$SELF/config/mooch.env" | head -1 || true)"
    CLIENT_API_KEY="$(sed -n 's/^CLIENT_API_KEY=//p' "$SELF/config/mooch.env" | head -1 || true)"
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
      - "busy" : a human is logged in right now (the LLM is paused to give them
                 the GPU). STOP retrying for now; it resumes by itself once
                 nobody is at the keyboard, so a later attempt may succeed.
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
    ask_engine
    engine_require
    detect_gpu
    _eref="$(resolve_engine_image)"
    ok "engine: ${ENGINE}  image: ${_eref:-built from $(engine_get BUILD_URL) @ ${ENGINE_REF_ARG:-$(engine_get BUILD_REF)}}"
    detect_network
    read_config
    setup_wol "$PC_MAC"

    if [ "$DRY_RUN" = 1 ]; then
        log "Dry run: no changes made."
        print_remote_prompt
        return 0
    fi

    ensure_account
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
    mooch engines                 which engines are installed (strata, polystrata, llamacpp)
    mooch pull <model>            pick a model - no root, downloads on first start
    mooch try [<model>]           run it in YOUR session, on the GPU
    mooch try --engine <name> ...  compare another engine (--env for any setting)
    mooch status                  see what is running
    mooch ls                      what is stored on disk, and how much it weighs
    mooch rm <name>               delete a stored model (no root)
    mooch config                  show settings;  mooch set idle <s>  to change them
    mooch logs                    follow the LLM + controller log
    mooch restart                 restart the LLM and controller
    mooch uninstall               remove MOOCH from this PC

  ${C_CYAN}One-time finish:${C_OFF} log out and back in (or reboot).
  You were added to the "mooch" group, and to "systemd-journal" for the logs.
  Both must be active in your shell AND in your systemd session before
  'mooch try' can use the GPU — a plain 'newgrp' is not enough for the service,
  so a full re-login (or a reboot) is the reliable way.

  Logs      : mooch logs
  Config    : ${CFG_DIR}/mooch.env
  Uninstall : mooch uninstall   (or: sudo ${SELF}/uninstall.sh)

EOF
    print_remote_prompt
}

main "$@"
