#!/bin/sh
# MOOCH's LLM supervisor (PID 1, with podman --init for signals + zombie reaping).
#
# It knows NOTHING about any engine: it reads the active engine's descriptor
# (/ctrl/engines/<engine>.conf, deployed by the installer) and starts the command
# that descriptor names, with the environment the descriptor asks for.
#
#  - the engine is ENGINE=... in /ctrl/settings.conf (default: strata);
#  - the model and the tuning come from /ctrl/models.conf;
#  - the engine restarts when models.conf changes (a model switch, no root);
#  - the GPU stays free while /ctrl/stop (a human is logged in) OR /ctrl/try (a
#    test instance runs in the user's session) exists, and the engine is started
#    AGAIN as soon as they are gone - so the LLM comes back the moment you log
#    out, without a reboot;
#  - it exits with the engine's own code if it dies (=> the unit's Restart=).
set -u

CTRL="${MOOCH_CTRL:-/ctrl}"     # overridable only so this script can be tested
CONF="$CTRL/models.conf"
SETTINGS="$CTRL/settings.conf"
ENGINES="$CTRL/engines"
HOLD_STOP="$CTRL/stop"
HOLD_TRY="$CTRL/try"
STORE_IN=/data

REF= FAMILY= MODEL= CONTEXT= KV= VISION=

read_conf() {   # the model + tuning, from the shared models.conf
    [ -r "$CONF" ] || return 0
    while IFS='=' read -r k v; do
        case "$k" in
            REF|FAMILY|MODEL|CONTEXT|KV|VISION) export "$k=$v" ;;
        esac
    done < "$CONF"
    [ -n "${REF:-}" ] || REF="${FAMILY:-}/${MODEL:-}"
    # "file:<name>" -> a .gguf already in the shared folder (see: mooch fetch)
    FNAME= FPATH=
    case "${REF:-}" in
        file:*) FNAME="${REF#file:}"; FPATH="/data/gguf/$FNAME" ;;
    esac
}

desc() {   # $1 = engine, $2 = descriptor key
    sed -n "s/^$2=//p" "$ENGINES/$1.conf" 2>/dev/null | head -1
}

render() {  # fill {placeholders} - sed, so it works on any /bin/sh
    printf '%s' "$1" | sed \
        -e "s|{ref}|${REF:-}|g" -e "s|{family}|${FAMILY:-}|g" -e "s|{model}|${MODEL:-}|g" \
        -e "s|{name}|${FNAME:-}|g" -e "s|{path}|${FPATH:-}|g" \
        -e "s|{context}|${CONTEXT:-}|g" -e "s|{kv}|${KV:-}|g" -e "s|{vision}|${VISION:-}|g" \
        -e "s|{store}|$STORE_IN|g" -e "s|{gguf}|$(desc "$ENGINE" SHARED_GGUF)|g"
}

conf_snapshot() { cat "$CONF" 2>/dev/null || true; }
held() { [ -e "$HOLD_STOP" ] || [ -e "$HOLD_TRY" ]; }

# --- which engine, and how to start it ---------------------------------------
ENGINE=""
if [ -r "$SETTINGS" ]; then ENGINE="$(sed -n 's/^ENGINE=//p' "$SETTINGS" | head -1)"; fi
[ -n "$ENGINE" ] || ENGINE=strata
CMD="$(desc "$ENGINE" CMD)"
WORKDIR="$(desc "$ENGINE" WORKDIR)"

CHILD=""

build_env() {
    local k v modelkey=MODEL_ENV
    [ -n "${FNAME:-}" ] && modelkey=MODEL_ENV_LOCAL     # a fetched local .gguf
    ENVV=""
    for k in $modelkey TUNING_ENV DEFAULT_ENV ENV_STORE; do
        v="$(render "$(desc "$ENGINE" "$k")")"
        [ -n "$v" ] && ENVV="$ENVV $v"
    done
    ENVV="$(printf '%s' "$ENVV" | tr -s ' ')"
}

start_engine() {
    read_conf
    build_env
    echo "[supervise] engine=$ENGINE model=${REF:-?} cmd=$CMD"
    echo "[supervise] env=$ENVV"
    [ -n "$WORKDIR" ] && cd "$WORKDIR" 2>/dev/null
    # shellcheck disable=SC2086
    env $ENVV sh -c "$CMD" &
    CHILD=$!
}

stop_engine() {
    [ -n "$CHILD" ] || return 0
    echo "[supervise] the GPU is needed elsewhere -> stopping $ENGINE"
    kill -TERM "$CHILD" 2>/dev/null
    wait "$CHILD" 2>/dev/null
    CHILD=""
}

# A stale flag may survive a reboot: wait for the controller to clear it before
# starting the engine (otherwise we would cut the LLM for nothing). Max 30 s.
i=0
while held && [ "$i" -lt 30 ]; do sleep 1; i=$((i+1)); done

[ -n "$CMD" ] || { echo "[supervise] FATAL: no CMD in $ENGINES/$ENGINE.conf"; exit 1; }
start_engine
LAST="$(conf_snapshot)"

while :; do
    if held; then
        stop_engine
        sleep 2
        continue
    fi
    if [ -z "$CHILD" ]; then
        start_engine
        LAST="$(conf_snapshot)"
    fi
    if ! kill -0 "$CHILD" 2>/dev/null; then
        # the engine died on its own: propagate its code (unit Restart=on-failure)
        wait "$CHILD"
        exit $?
    fi
    CUR="$(conf_snapshot)"
    if [ "$CUR" != "$LAST" ]; then
        echo "[supervise] models.conf changed -> restarting $ENGINE with the new model"
        LAST="$CUR"
        stop_engine
        start_engine
    fi
    sleep 2
done
