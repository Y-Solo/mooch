#!/usr/bin/env bash
# =============================================================================
# LLM headless — uninstaller (root):   sudo ./uninstall.sh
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
POLKIT_RULES=(
    /etc/polkit-1/rules.d/50-llm-headless.rules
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
systemctl daemon-reload 2>/dev/null || true
systemctl reset-failed 2>/dev/null || true

echo
echo "[uninstall] DONE. Check (should be empty):  id $LLM_USER"
echo "Nothing was installed in /etc by this project, except the polkit rule removed above."
