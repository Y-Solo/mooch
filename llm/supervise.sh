#!/bin/sh
# LLM supervisor (PID 1 via tini).
#  - starts Strata with the active model from /ctrl/models.conf;
#  - restarts it when models.conf changes (model switch, NO root);
#  - keeps the GPU free while /ctrl/stop (a human is logged in) OR /ctrl/try (a
#    test instance is running in the user's session) exists, and starts Strata
#    AGAIN as soon as they are gone - so the LLM comes back the moment you log
#    out, without a reboot;
#  - exits with Strata's own code if it dies (=> the unit's Restart=on-failure).
set -u

CONF=/ctrl/models.conf
HOLD_STOP=/ctrl/stop
HOLD_TRY=/ctrl/try

read_conf() {   # export FAMILY/MODEL/CONTEXT/KV/VISION from the shared conf
    [ -r "$CONF" ] || return 0
    while IFS='=' read -r k v; do
        case "$k" in
            FAMILY|MODEL|CONTEXT|KV|VISION) export "$k=$v" ;;
        esac
    done < "$CONF"
}

conf_snapshot() { cat "$CONF" 2>/dev/null || true; }

# True while the GPU must stay free for the human / a test instance.
held() { [ -e "$HOLD_STOP" ] || [ -e "$HOLD_TRY" ]; }

CHILD=""

start_strata() {
    read_conf
    echo "[supervise] starting Strata (FAMILY=${FAMILY:-?} MODEL=${MODEL:-?})"
    /opt/strata/entrypoint.sh run &
    CHILD=$!
}

stop_strata() {
    [ -n "$CHILD" ] || return 0
    echo "[supervise] the GPU is needed elsewhere -> stopping Strata"
    kill -TERM "$CHILD" 2>/dev/null
    wait "$CHILD" 2>/dev/null
    CHILD=""
}

# A stale flag may survive a reboot: wait for the controller to clear it before
# starting Strata (otherwise we would cut the LLM for nothing). Max 30 s.
i=0
while held && [ "$i" -lt 30 ]; do sleep 1; i=$((i+1)); done

start_strata
LAST="$(conf_snapshot)"

while :; do
    if held; then
        stop_strata
        sleep 2
        continue
    fi
    if [ -z "$CHILD" ]; then
        start_strata
        LAST="$(conf_snapshot)"
    fi
    if ! kill -0 "$CHILD" 2>/dev/null; then
        # Strata died on its own: propagate its code (unit Restart=on-failure).
        wait "$CHILD"
        exit $?
    fi
    CUR="$(conf_snapshot)"
    if [ "$CUR" != "$LAST" ]; then
        echo "[supervise] models.conf changed -> restarting Strata with the new model"
        LAST="$CUR"
        stop_strata
        start_strata
    fi
    sleep 2
done
