#!/usr/bin/env bash
# =============================================================================
# MOOCH — uninstaller (root):   sudo ./uninstall.sh
# Removes the "llm" account, its containers, images and data, and any polkit
# rule the installer added. Keeps this source checkout.
#
#   KEEP_DATA=1 sudo ./uninstall.sh   -> back the model up first (~11 GB) to
#                                        /home/<caller>/llm-strata-data.bak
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
POLKIT_RULES=(
    /etc/polkit-1/rules.d/50-mooch.rules
    /etc/polkit-1/rules.d/50-llm-headless.rules   # legacy name from older versions
    /etc/polkit-1/rules.d/49-llm-poweroff.rules   # legacy name from older versions
)

die() { echo "ERR: $*" >&2; exit 1; }
[ "$(id -u)" = 0 ] || die "run me with sudo"

echo "[uninstall] 1/4 stopping services"
uid="$(id -u "$LLM_USER" 2>/dev/null || true)"
if [ -n "$uid" ]; then
    systemctl --user -M "${LLM_USER}@.host" stop llm-controller.service llm.service 2>/dev/null || true
fi

if [ "$KEEP_DATA" = 1 ] && [ -d "$LLM_HOME/strata-data" ] && [ "$CALLER" != root ]; then
    echo "[uninstall] 2/4 backing the model up -> /home/$CALLER/llm-strata-data.bak"
    rm -rf "/home/$CALLER/llm-strata-data.bak"
    mv "$LLM_HOME/strata-data" "/home/$CALLER/llm-strata-data.bak"
    chown -R "$CALLER":"$CALLER" "/home/$CALLER/llm-strata-data.bak" 2>/dev/null || true
else
    echo "[uninstall] 2/4 not backing the model up (KEEP_DATA=$KEEP_DATA)"
fi

echo "[uninstall] 3/4 disabling linger and removing the '$LLM_USER' account"
loginctl disable-linger "$LLM_USER" 2>/dev/null || true
sleep 1
userdel -r "$LLM_USER" 2>/dev/null || true
rm -rf "$LLM_HOME" 2>/dev/null || true
[ -n "$uid" ] && rm -rf "/run/user/$uid" 2>/dev/null || true

echo "[uninstall] 4/4 cleaning up"
for rule in "${POLKIT_RULES[@]}"; do rm -f "$rule"; done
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
        rm -f "$home/.local/bin/mooch" "$home/.local/bin/mooch-panel" \
              "$home/.local/share/applications/mooch.desktop"
    fi
fi
gpasswd -d "$CALLER" "$LLM_GROUP" >/dev/null 2>&1 || true
groupdel "$LLM_GROUP" >/dev/null 2>&1 || true
systemctl daemon-reload 2>/dev/null || true
systemctl reset-failed 2>/dev/null || true

echo
echo "[uninstall] DONE. Check (should be empty):  id $LLM_USER"
echo "Removed: the polkit rule, the Wake-on-LAN link, /usr/local/{bin,lib}/mooch*, $SHARED_DIR,"
echo "         and the per-user tools."
