#!/bin/sh
# LLM supervisor (PID 1 via tini).
#  - reads the active model from /ctrl/models.conf (falls back to the env);
#  - launches Strata with it;
#  - restarts Strata when /ctrl/models.conf changes (model switch, NO root);
#  - stops Strata and exits 0 when /ctrl/stop appears (a human logged in);
#  - otherwise propagates Strata's exit code (=> the unit's Restart=on-failure).
set -u

CONF=/ctrl/models.conf

read_conf() {   # export FAMILY/MODEL/CONTEXT/KV/VISION from the shared conf
    [ -r "$CONF" ] || return 0
    while IFS='=' read -r k v; do
        case "$k" in
            FAMILY|MODEL|CONTEXT|KV|VISION) export "$k=$v" ;;
        esac
    done < "$CONF"
}

conf_snapshot() { cat "$CONF" 2>/dev/null || true; }

# A stale /ctrl/stop may survive a reboot: wait for the controller to clear it
# before starting Strata (otherwise we would cut the LLM for nothing). Max 30 s.
i=0
while [ -e /ctrl/stop ] && [ "$i" -lt 30 ]; do sleep 1; i=$((i+1)); done

start_strata() {
    read_conf
    echo "[supervise] starting Strata (FAMILY=${FAMILY:-?} MODEL=${MODEL:-?})"
    /opt/strata/entrypoint.sh run &
    CHILD=$!
}

start_strata
LAST="$(conf_snapshot)"

while kill -0 "$CHILD" 2>/dev/null; do
    if [ -e /ctrl/stop ]; then
        echo "[supervise] /ctrl/stop detected -> stopping the LLM cleanly"
        kill -TERM "$CHILD" 2>/dev/null
        wait "$CHILD" 2>/dev/null
        exit 0
    fi
    CUR="$(conf_snapshot)"
    if [ "$CUR" != "$LAST" ]; then
        echo "[supervise] models.conf changed -> restarting Strata with the new model"
        LAST="$CUR"
        kill -TERM "$CHILD" 2>/dev/null
        wait "$CHILD" 2>/dev/null
        start_strata
        continue
    fi
    sleep 2
done

wait "$CHILD"
exit $?
