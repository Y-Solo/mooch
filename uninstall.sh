#!/usr/bin/env bash
# =============================================================================
# Désinstallation — PARTIE ROOT :  sudo ./uninstall.sh
# Retire le compte « llm », ses conteneurs, images et données.
# Conserve le dépôt ~/llm-headless (code source).
#
# KEEP_DATA=1 sudo ./uninstall.sh  -> sauvegarde d'abord le modèle (~11 Go)
#                                     dans /home/<utilisateur>/llm-strata-data.bak
# =============================================================================
set -uo pipefail

LLM_USER=llm
LLM_HOME="/home/$LLM_USER"
CALLER="${SUDO_USER:-root}"
KEEP_DATA="${KEEP_DATA:-0}"

die() { echo "ERR: $*" >&2; exit 1; }
[ "$(id -u)" = 0 ] || die "à lancer avec sudo"

echo "[uninstall] 1/4 arrêt des services"
uid="$(id -u "$LLM_USER" 2>/dev/null || true)"
if [ -n "$uid" ]; then
    runuser -u "$LLM_USER" -- env HOME="$LLM_HOME" XDG_RUNTIME_DIR="/run/user/$uid" \
        DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$uid/bus" \
        systemctl --user stop llm-controller.service llm.service 2>/dev/null || true
fi

if [ "$KEEP_DATA" = 1 ] && [ -d "$LLM_HOME/strata-data" ] && [ "$CALLER" != root ]; then
    echo "[uninstall] 2/4 sauvegarde du modèle -> /home/$CALLER/llm-strata-data.bak"
    rm -rf "/home/$CALLER/llm-strata-data.bak"
    mv "$LLM_HOME/strata-data" "/home/$CALLER/llm-strata-data.bak"
    chown -R "$CALLER":"$CALLER" "/home/$CALLER/llm-strata-data.bak" 2>/dev/null || true
else
    echo "[uninstall] 2/4 pas de sauvegarde du modèle (KEEP_DATA=$KEEP_DATA)"
fi

echo "[uninstall] 3/4 linger + suppression du compte (et de $LLM_HOME)"
loginctl disable-linger "$LLM_USER" 2>/dev/null || true
sleep 1
userdel -r "$LLM_USER" 2>/dev/null || true
rm -rf "$LLM_HOME" /run/user/"$uid" 2>/dev/null || true

echo "[uninstall] 4/4 nettoyage systemd"
rm -f /etc/polkit-1/rules.d/49-llm-poweroff.rules
systemctl daemon-reload
systemctl reset-failed 2>/dev/null || true

echo
echo "[uninstall] TERMINÉ. Contrôle (doit être vide) :  id $LLM_USER"
echo "Aucun fichier n'a été installé dans /etc par ce projet."
echo "Rappel : l'ancien système (llmsvc, /etc/systemd/system/llm-*, /usr/local/sbin/llm-*)"
echo "se retire séparément avec : sudo ~/llm-headless-wol/pc/uninstall.sh"
