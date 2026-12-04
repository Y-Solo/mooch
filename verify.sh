#!/usr/bin/env bash
# =============================================================================
# MOOCH — one-shot verification.  Run as root:   sudo ./verify.sh
#
# Checks the whole installation in one pass and prints a PASS/FAIL summary.
# Read-only: it changes nothing (it does not restart anything — use diag.sh for
# that). Exit code 0 = all checks passed, 1 = at least one failed.
# =============================================================================
set -uo pipefail

LLM_USER=llm
LLM_HOME="/home/$LLM_USER"
UNIT_DIR="$LLM_HOME/.config/containers/systemd"
CFG="$LLM_HOME/.config/mooch/mooch.env"
SHARED=/var/lib/mooch
POLKIT=/etc/polkit-1/rules.d/50-mooch.rules
WOL_LINK=/etc/systemd/network/50-wol.link
ADMIN=/usr/local/bin/mooch-admin
UNINST=/usr/local/lib/mooch/uninstall.sh
LLM_GROUP=mooch
PORT=8081
CALLER="${SUDO_USER:-}"
SELF="$(cd "$(dirname "$0")" && pwd)"      # the checkout/installed copy (drift checks)

[ "$(id -u)" = 0 ] || { echo "verify.sh: run me with sudo" >&2; exit 1; }

C_G=$'\033[1;32m'; C_R=$'\033[1;31m'; C_Y=$'\033[1;33m'; C_D=$'\033[2m'; C_0=$'\033[0m'
[ -t 1 ] || { C_G=; C_R=; C_Y=; C_D=; C_0=; }

PASS=0; FAIL=0; WARN=0
ok()   { printf '  %s[ OK ]%s %s\n' "$C_G" "$C_0" "$*"; PASS=$((PASS+1)); }
ko()   { printf '  %s[FAIL]%s %s\n' "$C_R" "$C_0" "$*"; FAIL=$((FAIL+1)); }
warn() { printf '  %s[WARN]%s %s\n' "$C_Y" "$C_0" "$*"; WARN=$((WARN+1)); }
inf()  { printf '  %s[ -- ]%s %s\n' "$C_D" "$C_0" "$*"; }
sec()  { printf '\n%s== %s ==%s\n' "$C_D" "$1" "$C_0"; }

as_llm() {
    systemd-run --collect --wait --pipe --quiet \
        --uid="$(id -u "$LLM_USER")" --gid="$(id -g "$LLM_USER")" \
        --setenv=HOME="$LLM_HOME" --setenv=XDG_RUNTIME_DIR="/run/user/$(id -u "$LLM_USER")" \
        --setenv=DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(id -u "$LLM_USER")/bus" \
        "$@" 2>/dev/null
}

# ---------------------------------------------------------------------------
sec "1. Service account"
if id "$LLM_USER" >/dev/null 2>&1; then
    ok "account '$LLM_USER' exists (uid=$(id -u "$LLM_USER"))"
else
    ko "account '$LLM_USER' MISSING — is MOOCH installed?"
fi
[ -f "/var/lib/systemd/linger/$LLM_USER" ] && ok "linger enabled for '$LLM_USER'" || ko "linger NOT enabled"
grep -q "^$LLM_USER:" /etc/subuid 2>/dev/null && ok "subuid: $(grep "^$LLM_USER:" /etc/subuid)" || ko "subuid entry missing"
grep -q "^$LLM_USER:" /etc/subgid 2>/dev/null && ok "subgid: $(grep "^$LLM_USER:" /etc/subgid)" || ko "subgid entry missing"
[ -d "/run/user/$(id -u "$LLM_USER" 2>/dev/null)" ] && ok "runtime dir /run/user/$(id -u "$LLM_USER")" \
    || warn "runtime dir missing (the user manager may not be up yet)"

sec "2. Groups"
getent group "$LLM_GROUP" >/dev/null && ok "group '$LLM_GROUP' exists (gid=$(getent group "$LLM_GROUP" | cut -d: -f3))" \
    || ko "group '$LLM_GROUP' MISSING"
if [ -n "$CALLER" ] && [ "$CALLER" != root ]; then
    id -nG "$CALLER" 2>/dev/null | tr ' ' '\n' | grep -qx "$LLM_GROUP" \
        && ok "$CALLER is a member of '$LLM_GROUP'" || ko "$CALLER is NOT in '$LLM_GROUP'"
    id -nG "$CALLER" 2>/dev/null | tr ' ' '\n' | grep -qx systemd-journal \
        && ok "$CALLER is in 'systemd-journal' (mooch logs)" || warn "$CALLER is NOT in 'systemd-journal' (mooch logs will fail)"
    # The systemd *session* (the manager) must carry the group too: 'mooch try'
    # passes it to the container with keep-groups.
    mgr="$(ps -u "$CALLER" -o pid=,args= 2>/dev/null | awk '/systemd --user/ && !/awk/ {print $1; exit}')"
    gid="$(getent group "$LLM_GROUP" | cut -d: -f3)"
    if [ -n "$mgr" ] && awk -v g="$gid" '/^Groups:/{for(i=2;i<=NF;i++) if($i==g) f=1} END{exit(f?0:1)}' "/proc/$mgr/status"; then
        ok "the systemd session of $CALLER carries '$LLM_GROUP' (mooch try works)"
    else
        ko "the systemd session of $CALLER does NOT carry '$LLM_GROUP' — log out fully and back in (or reboot)"
    fi
else
    inf "no SUDO_USER: skipped the per-user group checks"
fi

sec "3. Deployed files"
for f in "$UNIT_DIR/llm.container" "$UNIT_DIR/llm-controller.container" "$CFG" "$ADMIN" "$UNINST"; do
    [ -f "$f" ] && ok "$f" || ko "$f MISSING"
done
[ -f "$POLKIT" ] && ok "$POLKIT (idle power-off grant)" || warn "$POLKIT absent (idle power-off disabled)"
[ -f "$WOL_LINK" ] && ok "$WOL_LINK (Wake-on-LAN)" || warn "$WOL_LINK absent (WoL will not survive a reboot)"

sec "4. Shared control dir"
[ -d "$SHARED" ] && ok "$SHARED ($(stat -c '%A %U:%G' "$SHARED"))" || ko "$SHARED MISSING"
for f in models.conf settings.conf known.list; do
    [ -e "$SHARED/$f" ] && ok "$SHARED/$f ($(stat -c '%A %U:%G' "$SHARED/$f"))" || ko "$SHARED/$f MISSING"
done
if ls "$SHARED"/engines/*.conf >/dev/null 2>&1; then
    ok "engines: $(ls "$SHARED"/engines/*.conf 2>/dev/null | sed -n 's|.*/||;s|\.conf$||p' | tr '\n' ' ')"
else
    ko "$SHARED/engines MISSING (or empty)"
fi
inf "active model: $(sed -n 's/^FAMILY=//p' "$SHARED/models.conf" 2>/dev/null)/$(sed -n 's/^MODEL=//p' "$SHARED/models.conf" 2>/dev/null)"
inf "model store: $(du -sh "$SHARED/data" 2>/dev/null | cut -f1) in $SHARED/data"
[ -d "$SHARED/data/gguf" ] && ok "$SHARED/data/gguf (shared GGUF folder, $(stat -c '%A %U:%G' "$SHARED/data/gguf"))" \
    || warn "$SHARED/data/gguf absent (only needed by GGUF engines)"

sec "4b. Engine descriptors"
ENG="$(sed -n 's/^ENGINE=//p' "$SHARED/settings.conf" 2>/dev/null | head -1)"
[ -n "$ENG" ] || ENG=strata
inf "active engine (settings.conf): $ENG"
[ -r "$SHARED/engines/$ENG.conf" ] && ok "descriptor of the active engine: $SHARED/engines/$ENG.conf" \
    || ko "no descriptor for '$ENG' -> the supervisor cannot start anything"
for f in "$SHARED"/engines/*.conf; do
    [ -e "$f" ] || continue
    n="$(basename "$f" .conf)"
    sed -n 's/^CMD=//p' "$f" | grep -q . || ko "$n: no CMD in the descriptor"
    img="$(sed -n 's/^IMAGE=//p' "$f" | head -1)"
    url="$(sed -n 's/^BUILD_URL=//p' "$f" | head -1)"
    if [ -z "$img" ] && [ -z "$url" ]; then
        ko "$n: neither IMAGE nor BUILD_URL (nothing to run)"
    else
        case "$img" in
            *:latest)   ko "$n: pins a MOVING tag ($img)" ;;
            *@sha256:*) ok "$n: image digest-pinned" ;;
            '')         ok "$n: built from $url" ;;
            *)          ok "$n: image $img" ;;
        esac
    fi
done
if [ -d "$SELF/engines" ]; then
    for f in "$SELF"/engines/*.conf; do
        b="$(basename "$f")"
        cmp -s "$f" "$SHARED/engines/$b" 2>/dev/null \
            || warn "descriptor drift: $b differs from the shipped one (re-install to refresh)"
    done
fi
# What each source-built engine was actually built from ('latest' is resolved to
# a concrete tag at build time; the file records the tag AND the commit).
for f in "$SHARED"/engines/*.built; do
    [ -e "$f" ] || continue
    inf "engine built: $(basename "$f" .built) $(sed -n 's/^ref=//p' "$f" | head -1) @ $(sed -n 's/^commit=//p' "$f" | head -1 | cut -c1-12)"
done
# The extra engine settings the human edits with 'mooch arg' (no root).
if [ -e "$SHARED/engine.env" ]; then
    ok "engine settings: $SHARED/engine.env"
    [ -n "$(find "$SHARED/engine.env" -perm -0020 2>/dev/null)" ] \
        && ok "  group-writable (mooch arg works with no root)" \
        || warn "  not group-writable -> 'mooch arg' would fail"
else
    warn "$SHARED/engine.env missing (re-install to get it)"
fi

sec "5. Per-user 'try' service"
if [ -n "$CALLER" ] && [ "$CALLER" != root ]; then
    h="$(getent passwd "$CALLER" | cut -d: -f6)"
    u="$h/.config/containers/systemd/mooch-try.container"
    # The unit is generated on demand by 'mooch try': it exists only while a test
    # instance is running, so its absence is normal.
    if [ -f "$u" ]; then
        ok "$u (a test instance is running)"
        grep -q 'PartOf=graphical-session.target' "$u" && ok "  PartOf=graphical-session.target (stops at logout)" \
            || ko "  missing PartOf=graphical-session.target"
        e="$h/.config/mooch/try.env"
        if [ -f "$e" ]; then
            # Every line must be ONE KEY=VALUE. A value holding a space means a
            # LIST of settings was written as a single assignment, and the
            # container would receive one bogus variable instead of several.
            tot="$(grep -cvE '^#|^$' "$e")"
            bad="$(grep -vE '^#|^$' "$e" | grep -cvE '^[A-Za-z_][A-Za-z0-9_]*=[^ ]*$')"
            [ "$bad" = 0 ] && ok "  try.env: $tot clean KEY=VALUE line(s)" \
                || ko "  try.env: $bad line(s) hold more than one assignment"
        else
            warn "  $e absent"
        fi
    else
        inf "no mooch-try unit (normal: 'mooch try' writes it on demand)"
    fi
fi
if systemctl --user -M "${CALLER:-nobody}@.host" is-active mooch-try.service >/dev/null 2>&1; then
    inf "mooch-try.service is ACTIVE (a test instance is running)"
else
    inf "mooch-try.service is not running (normal)"
fi

sec "6. Container images (account $LLM_USER)"
imgs="$(as_llm podman images --format '{{.Repository}}:{{.Tag}}' 2>/dev/null)"
for want in localhost/llm:latest localhost/llm-controller:latest; do
    grep -qx "$want" <<<"$imgs" && ok "$want" || ko "$want MISSING"
done
inf "engine: $(sed -n 's/^ENGINE=//p' "$SHARED/settings.conf" 2>/dev/null | head -1 || echo strata)"
grep -qE 'strata|llama\.cpp|engine-' <<<"$imgs" && ok "engine base image present" \
    || warn "engine base image not found in the '$LLM_USER' storage"
# The image of the ACTIVE engine must be there, or the always-on LLM cannot start.
aimg="$(sed -n 's/^IMAGE=//p' "$SHARED/engines/${ENG:-strata}.conf" 2>/dev/null | head -1)"
if [ -n "$aimg" ]; then
    abase="${aimg%%\{*}"; abase="${abase%:}"; abase="${abase%-}"
    grep -q "$abase" <<<"$imgs" && ok "image of the active engine: $abase" \
        || ko "image of the active engine MISSING ($abase) — the LLM cannot start"
fi

sec "7. Services (account $LLM_USER)"
for u in llm.service llm-controller.service; do
    if systemctl --user -M "$LLM_USER@.host" is-active "$u" >/dev/null 2>&1; then
        ok "$u active"
    else
        ko "$u NOT active"
    fi
done
inf "containers: $(as_llm podman ps --format '{{.Names}}' 2>/dev/null | tr '\n' ' ')"

sec "8. Network / API"
ss -ltn 2>/dev/null | grep -q ":$PORT" && ok "port $PORT listening (controller)" || ko "port $PORT CLOSED"
curl -fsS -m3 "http://127.0.0.1:$PORT/health" >/dev/null 2>&1 && ok "GET :$PORT/health -> ok" || ko "GET :$PORT/health FAILED"
inf "GET :$PORT/models -> $(curl -fsS -m3 "http://127.0.0.1:$PORT/models" 2>/dev/null || echo '(unavailable)')"
ss -ltn 2>/dev/null | grep -q ':8080' && ok "port 8080 listening (the engine)" || inf "port 8080 closed (LLM paused or loading)"
ss -ltn 2>/dev/null | grep -q ':8090' && inf "port 8090 listening (mooch try instance)" || true

sec "9. GPU"
if command -v nvidia-smi >/dev/null 2>&1; then
    nvidia-smi --query-gpu=name,driver_version,memory.used,memory.total --format=csv,noheader 2>/dev/null | sed 's/^/  [ -- ] /'
else
    inf "nvidia-smi not found"
fi
{ [ -f /var/run/cdi/nvidia.yaml ] || [ -f /etc/cdi/nvidia.yaml ]; } && ok "NVIDIA CDI present" || warn "NVIDIA CDI absent"

sec "10. Runtime state (what the LLM should be doing)"
if [ -e "$SHARED/stop" ]; then
    inf "stop flag PRESENT -> a human is logged in: the LLM is paused (expected)"
else
    inf "no stop flag -> the LLM is allowed to serve"
fi
[ -e "$SHARED/try" ] && inf "try flag PRESENT -> a 'mooch try' instance holds the GPU" || inf "no try flag"
inf "human sessions: $(loginctl list-sessions --no-legend --no-pager 2>/dev/null | awk '{print $3"@"$4}' | tr '\n' ' ')"

# ---------------------------------------------------------------------------
printf '\n%s== SUMMARY ==%s\n' "$C_D" "$C_0"
printf '  %s%d passed%s, %s%d failed%s, %s%d warning(s)%s\n' \
    "$C_G" "$PASS" "$C_0" "$C_R" "$FAIL" "$C_0" "$C_Y" "$WARN" "$C_0"
if [ "$FAIL" -eq 0 ]; then
    printf '  %sAll good.%s\n' "$C_G" "$C_0"
    exit 0
else
    printf '  %s%d check(s) FAILED.%s\n' "$C_R" "$FAIL" "$C_0"
    exit 1
fi
