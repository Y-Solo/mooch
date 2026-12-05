#!/bin/sh
# MOOCH's LLM supervisor (PID 1, with podman --init for signals + zombie reaping).
#
# It knows NOTHING about any engine: it reads the active engine's descriptor
# (/ctrl/engines/<engine>.conf, deployed by the installer) and starts the command
# that descriptor names, with the environment the descriptor asks for.
#
#  - the engine is ENGINE=... in /ctrl/settings.conf (default: llamacpp);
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
USER_ENV="$CTRL/engine.env"     # extra engine settings, written by the human
STORE_IN=/data

REF= FAMILY= MODEL= CONTEXT= KV= VISION=
USER_KEYS=""                    # the keys engine.env sets (they win over the descriptor)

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
    # A missing <engine>.built is normal: an engine with a pinned prebuilt image is
    # never built here. Read it guardedly, exactly as the CLI does - this script has
    # no set -e today, so the failure is silent, but the same line in the CLI killed
    # the whole command with no message at all.
    EREF=""
    [ -r "$ENGINES/$ENGINE.built" ] && \
        EREF="$(sed -n 's/^ref=//p' "$ENGINES/$ENGINE.built" | head -1)"
    printf '%s' "$1" | sed \
        -e "s|{ref}|${REF:-}|g" -e "s|{family}|${FAMILY:-}|g" -e "s|{model}|${MODEL:-}|g" \
        -e "s|{name}|${FNAME:-}|g" -e "s|{path}|${FPATH:-}|g" \
        -e "s|{context}|${CONTEXT:-}|g" -e "s|{kv}|${KV:-}|g" -e "s|{vision}|${VISION:-}|g" \
        -e "s|{store}|$STORE_IN|g" -e "s|{gguf}|$(desc "$ENGINE" SHARED_GGUF)|g" \
        -e "s|{engine_ref}|${EREF}|g"
}

conf_snapshot() { { cat "$CONF" 2>/dev/null; cat "$USER_ENV" 2>/dev/null; } || true; }
held() { [ -e "$HOLD_STOP" ] || [ -e "$HOLD_TRY" ]; }

# True when engine.env sets this key: the human's choice wins over the descriptor.
user_sets() { case " ${USER_KEYS:-} " in *" $1 "*) return 0 ;; esac; return 1; }

# True for the keys the descriptor uses for the MODEL. That comes from models.conf
# ('mooch pull'), so engine.env must not shadow it - the two would disagree.
is_model_key() {
    local pair
    for pair in $(desc "$ENGINE" MODEL_ENV) $(desc "$ENGINE" MODEL_ENV_LOCAL); do
        case "$pair" in "$1"=*) return 0 ;; esac
    done
    return 1
}

# Extra engine settings (see: mooch arg). They are exported VERBATIM: a value may
# hold spaces - STRATA_SET="--kv-resident 32768 --basinkv" - which the word-split
# ENVV string below could not carry. Keys are checked, the handful of names that
# would break the engine's own environment are refused, and so are the model keys.
read_user_env() {
    [ -r "$USER_ENV" ] || return 0
    local line k v
    while IFS= read -r line || [ -n "$line" ]; do
        case "$line" in ''|'#'*) continue ;; *=*) ;; *) continue ;; esac
        k="${line%%=*}"; v="${line#*=}"
        case "$k" in [A-Za-z_]*) ;; *) continue ;; esac
        case "$k" in *[!A-Za-z0-9_]*) continue ;; esac
        case "$k" in PATH|HOME|PWD|IFS|ENV|SHELL|USER|LOGNAME|LD_*) continue ;; esac
        if is_model_key "$k"; then
            echo "[supervise] engine.env: '$k' names the model - set that with 'mooch pull', ignoring"
            continue
        fi
        export "$k=$v"
        USER_KEYS="$USER_KEYS $k"
    done < "$USER_ENV"
}

# --- which engine, and how to start it ---------------------------------------
ENGINE=""
if [ -r "$SETTINGS" ]; then ENGINE="$(sed -n 's/^ENGINE=//p' "$SETTINGS" | head -1)"; fi
[ -n "$ENGINE" ] || ENGINE=llamacpp
CMD="$(render "$(desc "$ENGINE" CMD)")"
WORKDIR="$(desc "$ENGINE" WORKDIR)"

CHILD=""

build_env() {
    local k v modelkey=MODEL_ENV pair out
    [ -n "${FNAME:-}" ] && modelkey=MODEL_ENV_LOCAL     # a fetched local .gguf
    ENVV=""
    for k in $modelkey TUNING_ENV DEFAULT_ENV ENV_STORE; do
        v="$(render "$(desc "$ENGINE" "$k")")"
        [ -n "$v" ] || continue
        # Drop every pair engine.env also sets: 'env' gives the descriptor the last
        # word otherwise, and the human's choice is the one that must win.
        out=""
        for pair in $v; do
            case "$pair" in
                *=*) user_sets "${pair%%=*}" || out="$out $pair" ;;
                *)   out="$out $pair" ;;
            esac
        done
        ENVV="$ENVV$out"
    done
    ENVV="$(printf '%s' "$ENVV" | tr -s ' ')"
}

start_engine() {
    read_conf
    read_user_env
    build_env
    echo "[supervise] engine=$ENGINE model=${REF:-?} cmd=$CMD"
    echo "[supervise] env=$ENVV"
    [ -r "$USER_ENV" ] && echo "[supervise] extra engine settings: $(sed -n 's/^\([A-Za-z_][A-Za-z0-9_]*\)=.*/\1/p' "$USER_ENV" | tr '\n' ' ')"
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
