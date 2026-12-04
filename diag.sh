#!/usr/bin/env bash
# =============================================================================
# MOOCH — full diagnostic. Read-only, except section 11 which restarts the
# controller (and, if it fails, replays the container command to expose the
# real error).   Run with:   sudo ./diag.sh
# =============================================================================
set -u
[ "$(id -u)" = 0 ] || { echo "run me with sudo"; exit 1; }

LLM_USER=llm
LLM_HOME=/home/llm
CFG="$LLM_HOME/.config/mooch/mooch.env"
UNIT_DIR="$LLM_HOME/.config/containers/systemd"
SHARED=/var/lib/mooch
POLKIT=/etc/polkit-1/rules.d/50-mooch.rules
WOL_LINK=/etc/systemd/network/50-wol.link
ADMIN=/usr/local/bin/mooch-admin
LLM_UID="$(id -u "$LLM_USER" 2>/dev/null || echo '')"
LLM_GID="$(id -g "$LLM_USER" 2>/dev/null || echo '')"
KO_N=0

sec() { printf '\n\033[1m=== %s ===\033[0m\n' "$1"; }
ok()  { printf '  [OK] %s\n' "$1"; }
ko()  { printf '  [KO] %s\n' "$1"; KO_N=$((KO_N+1)); }
inf() { printf '  [--] %s\n' "$1"; }

as_llm() {
    systemd-run --collect --wait --pipe --quiet --uid="$LLM_UID" --gid="$LLM_GID" \
        --setenv=HOME="$LLM_HOME" --setenv=XDG_RUNTIME_DIR="/run/user/$LLM_UID" \
        --setenv=DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$LLM_UID/bus" "$@"
}
u() { systemctl --user -M "$LLM_USER@.host" "$@"; }
dump_journal() {  # $1 = unit name
    local out
    out="$(journalctl "_SYSTEMD_USER_UNIT=$1" -n 80 --no-pager 2>&1)"
    case "$out" in ""|*"No entries"*) out="$(journalctl "_UID=$LLM_UID" -n 400 --no-pager 2>&1 | grep -iE "$1|podman" | tail -80)";; esac
    printf '%s\n' "${out:-  (nothing)}" | sed 's/^/  /'
}

# ---------------------------------------------------------------------------
sec "1. Service account"
[ -n "$LLM_UID" ] && ok "account $LLM_USER (uid=$LLM_UID gid=$LLM_GID)" || ko "account $LLM_USER MISSING"
[ -f "/var/lib/systemd/linger/$LLM_USER" ] && ok "linger enabled" || ko "linger NOT enabled"
grep -q "^$LLM_USER:" /etc/subuid && ok "subuid $(grep "^$LLM_USER:" /etc/subuid)" || ko "subuid missing"
grep -q "^$LLM_USER:" /etc/subgid && ok "subgid $(grep "^$LLM_USER:" /etc/subgid)" || ko "subgid missing"
[ -d "/run/user/$LLM_UID" ] && ok "runtime dir /run/user/$LLM_UID" || ko "runtime dir missing"

sec "2. Deployed files"
for f in "$UNIT_DIR/llm.container" "$UNIT_DIR/llm-controller.container" "$CFG" "$ADMIN"; do
    [ -f "$f" ] && ok "$f" || ko "$f MISSING"
done
# Optional: absent when --poweroff-backend=none, or when polkit is not installed.
[ -f "$POLKIT" ] && ok "$POLKIT" || inf "$POLKIT absent (idle power-off disabled)"
[ -d "$SHARED" ] && ok "$SHARED ($(stat -c '%A %U:%G' "$SHARED"))" || ko "$SHARED MISSING"
for f in models.conf settings.conf known.list; do
    [ -e "$SHARED/$f" ] && ok "$SHARED/$f" || inf "$SHARED/$f absent"
done
[ -f "$WOL_LINK" ] && ok "$WOL_LINK (Wake-on-LAN)" || inf "$WOL_LINK absent (WoL will not survive a reboot)"
inf "model data: $(du -sh "$SHARED/data" 2>/dev/null | cut -f1) in $SHARED/data"
if [ -d "$SHARED/data" ]; then
    inf "store entries: $(ls -1 "$SHARED"/data/*/ 2>/dev/null | head -8 | tr '\n' ' ')"
fi

sec "3. Podman images"
as_llm podman images --format '  {{.Repository}}:{{.Tag}}  ({{.Size}})' 2>/dev/null | grep -Ei 'llm|strata' || ko "no images"

sec "4. systemd units (user $LLM_USER)"
u list-units 'llm*' --all --no-pager 2>/dev/null | sed 's/^/  /'
u is-active llm.service >/dev/null 2>&1 && ok "llm.service ACTIVE" || inf "llm.service inactive"
u is-active llm-controller.service >/dev/null 2>&1 && ok "llm-controller.service ACTIVE" || ko "llm-controller.service INACTIVE"

sec "5. Containers (account $LLM_USER)"
as_llm podman ps -a --format '  {{.Names}}  {{.Status}}' 2>/dev/null || inf "(podman unavailable)"

sec "6. Controller journal"
dump_journal llm-controller.service

sec "7. LLM / Strata journal"
dump_journal llm.service

sec "8. API entry & LLM"
ss -ltn 2>/dev/null | grep -q ':8081' && ok "port 8081 listening (controller)" || ko "port 8081 CLOSED"
ss -ltn 2>/dev/null | grep -q ':8080' && ok "port 8080 listening (Strata)" || inf "port 8080 closed"
curl -fsS -m3 http://127.0.0.1:8081/health >/dev/null 2>&1 && ok ":8081/health -> ok" || ko ":8081/health FAILED"
inf "GET :8081/v1/models (proxy) -> HTTP $(curl -s -m5 -o /dev/null -w '%{http_code}' http://127.0.0.1:8081/v1/models 2>/dev/null)"
KEY="$(grep -m1 '^API_KEY=' "$CFG" 2>/dev/null | cut -d= -f2-)"
inf "GET :8080/v1/models (Strata) -> HTTP $(curl -s -m5 -o /dev/null -w '%{http_code}' -H "Authorization: Bearer $KEY" http://127.0.0.1:8080/v1/models 2>/dev/null)"

sec "9. GPU"
nvidia-smi --query-gpu=memory.used,memory.total --format=csv,noheader 2>/dev/null | sed 's/^/  [--] VRAM /'
if [ -f /var/run/cdi/nvidia.yaml ] || [ -f /etc/cdi/nvidia.yaml ]; then
    ok "NVIDIA CDI present"
else
    ko "NVIDIA CDI absent"
fi

sec "10. Boot & runtime state"
inf "default target: $(systemctl get-default)"
[ -e "$SHARED/stop" ] && inf "stop flag PRESENT (LLM cut for this boot)" || inf "no stop flag (LLM allowed)"
if [ -n "${SUDO_USER:-}" ] && [ "$SUDO_USER" != root ]; then
    H="$(getent passwd "$SUDO_USER" | cut -d: -f6)"
    inf "human home perms: $(stat -c '%A %U' "$H" 2>/dev/null)"
fi

# ---------------------------------------------------------------------------
sec "11. Restart the controller"
u reset-failed llm-controller.service 2>/dev/null
u start llm-controller.service 2>/dev/null
sleep 4
if u is-active llm-controller.service >/dev/null 2>&1; then
    ok "llm-controller.service STARTED"
    curl -fsS -m3 http://127.0.0.1:8081/health >/dev/null 2>&1 && ok ":8081/health -> ok" || ko ":8081/health FAILED"
else
    ko "llm-controller.service FAILED"
    u status llm-controller.service --no-pager -l 2>/dev/null | head -18 | sed 's/^/  /'

    sec "11b. Replaying the container command (real stderr)"
    as_llm podman run --name ctrl-dbg --replace --rm --cgroups=split --network host -d \
        --sdnotify=conmon --security-opt=no-new-privileges --security-opt label=disable \
        --cap-drop all --read-only --tmpfs /tmp \
        -v "$SHARED:/ctrl" \
        -v /run/dbus/system_bus_socket:/run/dbus/system_bus_socket \
        -v /run/systemd/system:/run/systemd/system:ro \
        --env-file "$CFG" localhost/llm-controller:latest 2>&1 | sed 's/^/  /'
    as_llm podman rm -f ctrl-dbg >/dev/null 2>&1 || true
fi

printf '\n\033[1m=== SUMMARY ===\033[0m\n'
[ "$KO_N" -eq 0 ] && printf '  \033[32mAll good.\033[0m\n' || printf '  \033[31m%d check(s) failed.\033[0m\n' "$KO_N"
echo
echo "Reminder — the full end-to-end cycle is:"
echo "  reboot -> greeter -> LLM starts and loads -> login -> LLM cut -> idle -> power-off."
