#!/usr/bin/env bash
# =============================================================================
# Diagnostic / test COMPLET du système « LLM headless ».
#   sudo ~/llm-headless/diag.sh
#
# Lecture seule SAUF : (a) section 11 qui relance le contrôleur, et
# (b) si besoin, rejouer la commande podman du contrôleur pour exposer l'erreur.
# =============================================================================
set -u
[ "$(id -u)" = 0 ] || { echo "à lancer avec sudo"; exit 1; }

LLM_USER=llm
LLM_HOME=/home/llm
CFG="$LLM_HOME/.config/llm-headless/llm.env"
CTRL="$LLM_HOME/.llm-ctrl"
LLM_UID="$(id -u "$LLM_USER" 2>/dev/null || echo '')"
KO_N=0

sec() { printf '\n\033[1m=== %s ===\033[0m\n' "$1"; }
ok()  { printf '  [OK] %s\n' "$1"; }
ko()  { printf '  [KO] %s\n' "$1"; KO_N=$((KO_N+1)); }
inf() { printf '  [--] %s\n' "$1"; }

as_llm() {
    systemd-run --collect --wait --pipe --quiet --uid="$LLM_UID" --gid="$LLM_UID" \
        --setenv=HOME="$LLM_HOME" --setenv=XDG_RUNTIME_DIR="/run/user/$LLM_UID" \
        --setenv=DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$LLM_UID/bus" "$@"
}
u() { systemctl --user -M "$LLM_USER@.host" "$@"; }
dump_journal() {  # $1 = unité
    local out
    out="$(journalctl "_SYSTEMD_USER_UNIT=$1" -n 80 --no-pager 2>&1)"
    case "$out" in ""|*"No entries"*) out="$(journalctl "_UID=$LLM_UID" -n 400 --no-pager 2>&1 | grep -iE "$1|podman" | tail -80)";; esac
    printf '%s\n' "${out:-  (rien)}" | sed 's/^/  /'
}

# ---------------------------------------------------------------------------
sec "1. Compte de service"
[ -n "$LLM_UID" ] && ok "compte $LLM_USER (uid=$LLM_UID)" || ko "compte $LLM_USER ABSENT"
[ -f "/var/lib/systemd/linger/$LLM_USER" ] && ok "linger activé" || ko "linger NON activé"
grep -q "^$LLM_USER:" /etc/subuid && ok "subuid $(grep "^$LLM_USER:" /etc/subuid)" || ko "subuid manquant"
grep -q "^$LLM_USER:" /etc/subgid && ok "subgid $(grep "^$LLM_USER:" /etc/subgid)" || ko "subgid manquant"
[ -d "/run/user/$LLM_UID" ] && ok "runtime dir /run/user/$LLM_UID" || ko "runtime dir absent"

sec "2. Fichiers déployés"
for f in "$LLM_HOME/.config/containers/systemd/llm.container" \
         "$LLM_HOME/.config/containers/systemd/llm-controller.container" "$CFG"; do
    [ -f "$f" ] && ok "$f" || ko "$f MANQUANT"
done
[ -d "$CTRL" ] && ok "répertoire drapeau $CTRL" || ko "$CTRL MANQUANT"
inf "données modèle : $(du -sh "$LLM_HOME/strata-data" 2>/dev/null | cut -f1)"
[ -f /etc/polkit-1/rules.d/49-llm-poweroff.rules ] && ok "règle polkit poweroff présente" || inf "pas de règle polkit"

sec "3. Images podman"
as_llm podman images --format '  {{.Repository}}:{{.Tag}}  ({{.Size}})' 2>/dev/null | grep -Ei 'llm|strata' || ko "aucune image"

sec "4. Unités systemd (utilisateur llm)"
u list-units 'llm*' --all --no-pager 2>/dev/null | sed 's/^/  /'
u is-active llm.service >/dev/null 2>&1 && ok "llm.service ACTIF" || inf "llm.service inactif"
u is-active llm-controller.service >/dev/null 2>&1 && ok "llm-controller.service ACTIF" || ko "llm-controller.service INACTIF"

sec "5. Conteneurs podman du compte llm"
as_llm podman ps -a --format '  {{.Names}}  {{.Status}}' 2>/dev/null || inf "(podman indisponible)"

sec "6. JOURNAL contrôleur"
dump_journal llm-controller.service

sec "7. JOURNAL LLM/Strata"
dump_journal llm.service

sec "8. Entrée API & LLM"
ss -ltn 2>/dev/null | grep -q ':8081' && ok "port 8081 en écoute (contrôleur)" || ko "port 8081 FERMÉ"
ss -ltn 2>/dev/null | grep -q ':8080' && ok "port 8080 en écoute (Strata)" || inf "port 8080 fermé"
curl -fsS -m3 http://127.0.0.1:8081/health >/dev/null 2>&1 && ok ":8081/health -> ok" || ko ":8081/health KO"
inf "GET :8081/v1/models (proxy) -> HTTP $(curl -s -m5 -o /dev/null -w '%{http_code}' http://127.0.0.1:8081/v1/models 2>/dev/null)"
KEY="$(grep -m1 '^API_KEY=' "$CFG" 2>/dev/null | cut -d= -f2-)"
inf "GET :8080/v1/models (Strata) -> HTTP $(curl -s -m5 -o /dev/null -w '%{http_code}' -H "Authorization: Bearer $KEY" http://127.0.0.1:8080/v1/models 2>/dev/null)"

sec "9. GPU"
nvidia-smi --query-gpu=memory.used,memory.total --format=csv,noheader 2>/dev/null | sed 's/^/  [--] VRAM /'
[ -f /var/run/cdi/nvidia.yaml ] && ok "CDI NVIDIA présent" || ko "CDI NVIDIA absent"

sec "10. Ancien système & boot"
id llmsvc >/dev/null 2>&1 && ko "compte llmsvc ENCORE présent" || ok "compte llmsvc retiré"
ls /etc/systemd/system/llm-* >/dev/null 2>&1 && ko "unités /etc restantes" || ok "unités /etc retirées"
ls /usr/local/sbin/llm-* >/dev/null 2>&1 && ko "scripts /usr/local restants" || ok "scripts /usr/local retirés"
[ -d /var/lib/llmsvc ] && ko "/var/lib/llmsvc restant" || ok "/var/lib/llmsvc retiré"
inf "cible de démarrage : $(systemctl get-default)"
[ -f /etc/systemd/network/50-wol.link ] && ok "50-wol.link présent (WoL)" || ko "50-wol.link ABSENT"
inf "perms home : $(ls -ld /home/yannismichalet 2>/dev/null | awk '{print $1}')"
[ -e "$CTRL/stop" ] && inf "drapeau coupure PRÉSENT" || inf "pas de drapeau (LLM autorisé)"

# ---------------------------------------------------------------------------
sec "11. Relance du contrôleur"
u reset-failed llm-controller.service 2>/dev/null
u start llm-controller.service 2>/dev/null
sleep 4
if u is-active llm-controller.service >/dev/null 2>&1; then
    ok "llm-controller.service DÉMARRÉ"
    curl -fsS -m3 http://127.0.0.1:8081/health >/dev/null 2>&1 && ok ":8081/health -> ok" || ko ":8081/health KO"
else
    ko "llm-controller.service KO"
    u status llm-controller.service --no-pager -l 2>/dev/null | head -18 | sed 's/^/  /'

    sec "11b. Rejeu de la commande podman (stderr réel) en tant que llm"
    echo "  --- commande COMPLÈTE du Quadlet ---"
    as_llm podman run --name ctrl-dbg --replace --rm --cgroups=split --network host -d \
        --sdnotify=conmon \
        --security-opt=no-new-privileges --security-opt label=disable --cap-drop all \
        -v "$CTRL:/ctrl" \
        -v /run/dbus/system_bus_socket:/run/dbus/system_bus_socket \
        -v /run/systemd/system:/run/systemd/system:ro \
        --env-file "$CFG" \
        localhost/llm-controller:latest 2>&1 | sed 's/^/  /'
    echo "  -> exit=$?"
    as_llm podman rm -f ctrl-dbg >/dev/null 2>&1 || true

    sec "11c. Test incrémental (isolation de la cause)"
    run_t(){ printf '  [%s] %-24s -> ' "$1" "$2"; shift 2; as_llm "$@" >/dev/null 2>&1 && echo OK || echo KO; }
    run_t T1 "baseline"               podman run --rm --entrypoint /bin/true localhost/llm-controller:latest
    run_t T2 "+ network=host"         podman run --rm --network=host --entrypoint /bin/true localhost/llm-controller:latest
    run_t T3 "+ /run/systemd ro"      podman run --rm --network=host --entrypoint /bin/true -v /run/systemd/system:/run/systemd/system:ro localhost/llm-controller:latest
    run_t T4 "+ bus socket"           podman run --rm --network=host --entrypoint /bin/true -v /run/dbus/system_bus_socket:/run/dbus/system_bus_socket localhost/llm-controller:latest
    run_t T5 "+ /ctrl"                podman run --rm --network=host --entrypoint /bin/true -v "$CTRL:/ctrl" localhost/llm-controller:latest
    run_t T6 "+ env-file"             podman run --rm --network=host --entrypoint /bin/true --env-file "$CFG" localhost/llm-controller:latest
    echo "  (le premier KO indique l'option fautive)"

    sec "11d. FAIT DÉCISIF : rejeu DANS le gestionnaire UTILISATEUR (contexte réel)"
    echo "  --- minimal (--network=host) ---"
    systemd-run --user -M "$LLM_USER@.host" --collect --wait --pipe --quiet \
        podman run --rm --network=host --entrypoint /bin/true localhost/llm-controller:latest 2>&1 | sed 's/^/  /'
    echo "  -> exit=${PIPESTATUS[0]}"
    echo "  --- commande complète ---"
    systemd-run --user -M "$LLM_USER@.host" --collect --wait --pipe --quiet \
        podman run --name ctrl-dbg2 --replace --rm --network host -d --sdnotify=conmon \
        --security-opt=no-new-privileges --security-opt label=disable --cap-drop all \
        -v "$CTRL:/ctrl" -v /run/dbus/system_bus_socket:/run/dbus/system_bus_socket \
        -v /run/systemd/system:/run/systemd/system:ro --env-file "$CFG" \
        localhost/llm-controller:latest 2>&1 | sed 's/^/  /'
    echo "  -> exit=${PIPESTATUS[0]}"
    systemd-run --user -M "$LLM_USER@.host" podman rm -f ctrl-dbg2 >/dev/null 2>&1 || true

    sec "11e. Propriétés de l'unité (sandboxing éventuel)"
    u show llm-controller.service --no-pager 2>/dev/null \
        | grep -iE 'Protect|Private|Restrict|CapabilityBounding|NoNew|ReadOnlyPaths|InaccessiblePaths|DeviceAllow|NetworkNamespace|^Type=|^Environment=|Delegate|KillMode|WorkingDirectory' \
        | sed 's/^/  /'
fi

# ---------------------------------------------------------------------------
printf '\n\033[1m=== RÉSUMÉ ===\033[0m\n'
[ "$KO_N" -eq 0 ] && printf '  \033[32mTout est OK.\033[0m\n' || printf '  \033[31m%d point(s) en échec.\033[0m\n' "$KO_N"
echo
echo "Rappel : bout-en-bout = reboot -> GDM -> LLM monte/charge -> login -> coupure -> idle 60 s -> poweroff."
