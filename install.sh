#!/usr/bin/env bash
# =============================================================================
# Installation — PARTIE ROOT (à lancer UNE fois) :  sudo ./install.sh
# Réversible :  sudo ./uninstall.sh
#
# Tout le reste (conteneurs, images, données) vit dans le compte de service
# « llm » et son home. Le root se limite à : créer le compte, activer le
# linger, copier les Quadlet, et (SEULEMENT si nécessaire) une règle polkit.
# =============================================================================
set -euo pipefail
SELF="$(cd "$(dirname "$0")" && pwd)"

LLM_USER=llm
LLM_HOME="/home/$LLM_USER"
UNIT_DIR="$LLM_HOME/.config/containers/systemd"
CFG_DIR="$LLM_HOME/.config/llm-headless"
CTRL_DIR="$LLM_HOME/.llm-ctrl"
DATA_DIR="$LLM_HOME/strata-data"
# Source de la migration : le volume podman de l'ancien système (llmsvc).
# NB : le montage d'un volume est le sous-dossier « _data » (podman récent).
OLD_VOL_BASE="/var/lib/llmsvc/.local/share/containers/storage/volumes/strata-data"
OLD_VOL=""
for d in "$OLD_VOL_BASE/_data" "$OLD_VOL_BASE"; do
    if [ -d "$d" ] && [ -n "$(ls -A "$d" 2>/dev/null)" ]; then OLD_VOL="$d"; break; fi
done
POLKIT_RULE="/etc/polkit-1/rules.d/49-llm-poweroff.rules"

die() { echo "ERR: $*" >&2; exit 1; }
[ "$(id -u)" = 0 ] || die "à lancer avec sudo"

as_llm() {  # exécute une commande en tant que compte llm, avec son runtime dir
    local uid gid; uid="$(id -u "$LLM_USER")"; gid="$(id -g "$LLM_USER")"
    # Bluefin n'a pas « runuser » ; « setpriv » casse le loginuid -> podman
    # résout MAL les subuid (il prend la plage de root). On passe donc par un
    # service transient propre (systemd-run), qui donne loginuid/env corrects.
    if command -v systemd-run >/dev/null 2>&1; then
        systemd-run --collect --wait --pipe --quiet --uid="$uid" --gid="$gid" \
            --setenv=HOME="$LLM_HOME" \
            --setenv=XDG_RUNTIME_DIR="/run/user/$uid" \
            --setenv=DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$uid/bus" \
            "$@"
    else
        su -l "$LLM_USER" -s /bin/bash -c "$(printf '%q ' "$@")"
    fi
}

echo "==> 0/7 arrêt de l'ancien système s'il tourne (sans le supprimer : on migre son modèle)"
systemctl disable --now llm-boot-fallback.timer 2>/dev/null || true
systemctl stop llm-idle.service llm-input-watch.service llm-mode-decision.service llm-headless.target 2>/dev/null || true
OLD_UID="$(id -u llmsvc 2>/dev/null || true)"
if [ -n "$OLD_UID" ]; then
    runuser -u llmsvc -- env HOME=/var/lib/llmsvc XDG_RUNTIME_DIR="/run/user/$OLD_UID" \
        DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$OLD_UID/bus" \
        systemctl --user stop llm-headless.service 2>/dev/null || true
    runuser -u llmsvc -- env HOME=/var/lib/llmsvc XDG_RUNTIME_DIR="/run/user/$OLD_UID" \
        podman rm -f strata-rootless 2>/dev/null || true
    echo "    ancien système arrêté (GPU + port 8081 libérés)"
else
    echo "    (pas d'ancien système)"
fi

# Le design suppose un démarrage sur l'écran de login GDM (état de repos).
systemctl set-default graphical.target
echo "    cible de démarrage : graphical.target (GDM)"

# Wake-on-LAN : le PC doit pouvoir être réveillé depuis S5 (magic packet) par le
# NAS. On garantit le .link qui force WakeOnLan=magic sur l'interface filaire.
WOL_LINK=/etc/systemd/network/50-wol.link
if [ ! -e "$WOL_LINK" ]; then
    install -d /etc/systemd/network
    cat > "$WOL_LINK" <<'EOF'
[Match]
MACAddress=18:c0:4d:29:79:d8

[Link]
NamePolicy=kernel database onboard slot path
MACAddressPolicy=persistent
WakeOnLan=magic
EOF
    udevadm control --reload 2>/dev/null || true
    echo "    WoL : $WOL_LINK créé (WakeOnLan=magic)"
else
    echo "    WoL : $WOL_LINK déjà présent (conservé)"
fi

echo "==> 1/7 compte de service « $LLM_USER »"
if ! id "$LLM_USER" >/dev/null 2>&1; then
    useradd -m -s /bin/bash "$LLM_USER"; echo "    créé"
else
    echo "    déjà présent"
fi
loginctl enable-linger "$LLM_USER"
# S'assure que /run/user/<uid> existe (sinon podman rootless ne démarre pas).
systemctl start "user@$(id -u "$LLM_USER").service" 2>/dev/null || true
for _ in $(seq 1 20); do [ -d "/run/user/$(id -u "$LLM_USER")" ] && break; sleep 0.5; done
[ -d "/run/user/$(id -u "$LLM_USER")" ] || die "runtime dir du compte llm absent"

echo "==> 2/7 répertoires"
install -d -o "$LLM_USER" -g "$LLM_USER" "$UNIT_DIR" "$CFG_DIR" "$CTRL_DIR" "$DATA_DIR"

echo "==> 3/7 configuration -> $CFG_DIR/llm.env (source : config/llm.env)"
install -m 0600 -o "$LLM_USER" -g "$LLM_USER" "$SELF/config/llm.env" "$CFG_DIR/llm.env"
chown "$LLM_USER":"$LLM_USER" "$CFG_DIR/llm.env"; chmod 0600 "$CFG_DIR/llm.env"

echo "==> 4/7 migration éventuelle du modèle (~11 Go, évite un re-téléchargement)"
if [ -z "$OLD_VOL" ]; then
    echo "    pas d'ancien volume trouvé -> le LLM téléchargera le modèle au 1er démarrage"
elif [ -n "$(ls -A "$DATA_DIR" 2>/dev/null)" ]; then
    echo "    $DATA_DIR déjà peuplé -> migration ignorée"
else
    echo "    copie de $OLD_VOL vers $DATA_DIR ..."
    cp -a "$OLD_VOL/." "$DATA_DIR"/ || echo "    (copie partielle : le LLM complétera)"
    chown -R "$LLM_USER":"$LLM_USER" "$DATA_DIR"; echo "    OK"
fi

echo "==> 5/7 Quadlet -> $UNIT_DIR (+ build des images)"
install -m 0644 -o "$LLM_USER" -g "$LLM_USER" "$SELF"/quadlet/*.container "$UNIT_DIR"/

# Le contexte de build doit être lisible par le compte llm : ton home est en
# 0700 (et llm ne doit PAS y accéder) -> on copie les fichiers dans ~llm.
BUILD_DIR="$CFG_DIR/build"
install -d -o "$LLM_USER" -g "$LLM_USER" "$BUILD_DIR/controller" "$BUILD_DIR/llm"
install -m 0644 -o "$LLM_USER" -g "$LLM_USER" \
    "$SELF/controller/Containerfile" "$SELF/controller/controller.py" "$BUILD_DIR/controller/"
install -m 0644 -o "$LLM_USER" -g "$LLM_USER" \
    "$SELF/llm/Containerfile" "$SELF/llm/supervise.sh" "$BUILD_DIR/llm/"
as_llm podman build -t localhost/llm-controller:latest "$BUILD_DIR/controller"
as_llm podman build -t localhost/llm-strata:latest     "$BUILD_DIR/llm"

echo "==> 6/7 règle polkit pour le poweroff (compte $LLM_USER)"
# Nécessaire : le compte « llm » (session sans siège) n'est pas autorisé par
# défaut à éteindre le PC. On pose la règle de façon idempotente.
install -d -m 0755 /etc/polkit-1/rules.d
install -m 0644 "$SELF/polkit/49-llm-poweroff.rules" "$POLKIT_RULE"
echo "    $POLKIT_RULE installée (retirée par uninstall.sh)"

echo "==> 7/7 démarrage des services utilisateur"
as_llm systemctl --user daemon-reload
as_llm systemctl --user reset-failed llm-controller.service 2>/dev/null || true
# RESTART (et non start) : indispensable pour reprendre une image reconstruite.
as_llm systemctl --user restart llm-controller.service llm.service
sleep 4
SRV="$LLM_USER@.host"
systemctl --user -M "$SRV" is-active llm.service >/dev/null 2>&1 \
    && echo "    llm.service     : actif" || echo "    llm.service     : inactif"
systemctl --user -M "$SRV" is-active llm-controller.service >/dev/null 2>&1 \
    && echo "    llm-controller  : ACTIF" || echo "    llm-controller  : INACTIF (voir: journalctl _SYSTEMD_USER_UNIT=llm-controller.service)"
curl -fsS -m3 http://127.0.0.1:8081/health >/dev/null 2>&1 \
    && echo "    :8081/health    : ok" || echo "    :8081/health    : KO"

cat <<EOF

Terminé.
  Statut : systemctl --user -M $LLM_USER@ status llm.service llm-controller.service
  Logs   : journalctl --user -M $LLM_USER@ -u llm-controller -f
Désinstaller : sudo $SELF/uninstall.sh
EOF
