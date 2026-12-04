#!/usr/bin/env bash
# =============================================================================
# MOOCH — uninstaller (root):   sudo ./uninstall.sh
# Removes the "llm" account, its containers, images and data, and any polkit
# rule the installer added. Keeps this source checkout.
#
#   KEEP_DATA=1 sudo ./uninstall.sh   -> back the model store up first (~11 GB) to
#                                        /home/<caller>/mooch-models.bak
# =============================================================================
set -uo pipefail

LLM_USER=llm
LLM_HOME="/home/$LLM_USER"
CALLER="${SUDO_USER:-root}"
KEEP_DATA="${KEEP_DATA:-0}"
LLM_GROUP="mooch"
SHARED_DIR="/var/lib/mooch"
ADMIN_BIN="/usr/local/bin/mooch-admin"
ADMIN_LIB="/usr/local/lib/mooch"
WOL_LINK="/etc/systemd/network/50-wol.link"
POLKIT_RULE="/etc/polkit-1/rules.d/50-mooch.rules"

die() { echo "ERR: $*" >&2; exit 1; }
[ "$(id -u)" = 0 ] || die "run me with sudo"

echo "[uninstall] 1/4 stopping services"
uid="$(id -u "$LLM_USER" 2>/dev/null || true)"
if [ -n "$uid" ]; then
    systemctl --user -M "${LLM_USER}@.host" stop llm-controller.service llm.service 2>/dev/null || true
fi

if [ "$KEEP_DATA" = 1 ] && [ -d "$SHARED_DIR/data" ] && [ "$CALLER" != root ]; then
    echo "[uninstall] 2/4 backing the model store up -> /home/$CALLER/mooch-models.bak"
    rm -rf "/home/$CALLER/mooch-models.bak"
    mv "$SHARED_DIR/data" "/home/$CALLER/mooch-models.bak"
    chown -R "$CALLER":"$CALLER" "/home/$CALLER/mooch-models.bak" 2>/dev/null || true
else
    echo "[uninstall] 2/4 not backing the model up (KEEP_DATA=$KEEP_DATA)"
fi

echo "[uninstall] 3/4 disabling linger and removing the '$LLM_USER' account"
loginctl disable-linger "$LLM_USER" 2>/dev/null || true
# disable-linger does NOT stop the account's own systemd manager: userdel would
# then fail with "user is currently used by process". Stop it and wait.
if [ -n "$uid" ]; then
    loginctl terminate-user "$LLM_USER" 2>/dev/null || true
    systemctl stop "user@$uid.service" 2>/dev/null || true
    for _ in $(seq 1 20); do [ ! -d "/run/user/$uid" ] && break; sleep 0.5; done
fi
rm -rf "$LLM_HOME" 2>/dev/null || true
[ -n "$uid" ] && rm -rf "/run/user/$uid" 2>/dev/null || true
if id "$LLM_USER" >/dev/null 2>&1; then
    userdel -r "$LLM_USER" 2>/dev/null || userdel "$LLM_USER" 2>/dev/null || true
    if id "$LLM_USER" >/dev/null 2>&1; then
        echo "  !! the '$LLM_USER' account survived - remove it with:  sudo userdel -r $LLM_USER" >&2
    fi
fi

echo "[uninstall] 4/4 cleaning up"
rm -f "$POLKIT_RULE"
rm -f "$ADMIN_BIN"
rm -rf "$ADMIN_LIB"
rm -rf "$SHARED_DIR"
# Wake-on-LAN link file — only if it is the one we wrote.
if [ -f "$WOL_LINK" ] && grep -q 'WakeOnLan=magic' "$WOL_LINK" 2>/dev/null; then
    rm -f "$WOL_LINK"
    echo "[uninstall] removed $WOL_LINK"
fi
if [ "$CALLER" != root ]; then
    home="$(getent passwd "$CALLER" | cut -d: -f6)"
    if [ -n "$home" ]; then
        rm -f "$home/.local/bin/mooch"
        # The per-user "try" Quadlet + its env file (installed without root).
        rm -f "$home/.config/containers/systemd/mooch-try.container"
        rm -f "$home/.config/mooch/try.env"
        systemctl --user -M "${CALLER}@.host" daemon-reload 2>/dev/null || true
    fi
fi
gpasswd -d "$CALLER" "$LLM_GROUP" >/dev/null 2>&1 || true
groupdel "$LLM_GROUP" >/dev/null 2>&1 || true
systemctl daemon-reload 2>/dev/null || true
systemctl reset-failed 2>/dev/null || true

echo
echo "[uninstall] DONE. Check (should be empty):  id $LLM_USER"
echo "Removed: the polkit rule, the Wake-on-LAN link, /usr/local/{bin,lib}/mooch*, $SHARED_DIR"
echo "         (models, engine descriptors, the shared gguf folder) and the per-user tools."
echo "Note: images you pulled yourself for 'mooch try' live in YOUR podman storage; the"
echo "      uninstaller leaves your own storage alone (podman images / podman rmi)."
