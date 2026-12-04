#!/bin/sh
# Superviseur du LLM (PID 1 via tini).
#  - lance Strata (son entrypoint d'origine) ;
#  - si le drapeau /ctrl/stop apparaît, arrête Strata et sort en 0
#    (=> l'unité se met à l'arrêt et ne redémarre pas) ;
#  - si Strata meurt tout seul, on propage son code de sortie
#    (=> Restart=on-failure le relance).
set -u

# Un drapeau /ctrl/stop peut subsister d'un démarrage précédent (le fichier
# persiste sur disque). On attend que le contrôleur l'ait levé (il le fait au
# boot) AVANT de lancer Strata — sinon on couperait le LLM pour rien. Plafond 30 s.
i=0
while [ -e /ctrl/stop ] && [ "$i" -lt 30 ]; do
    sleep 1; i=$((i+1))
done

echo "[supervise] démarrage de Strata"
/opt/strata/entrypoint.sh run &
CHILD=$!

while kill -0 "$CHILD" 2>/dev/null; do
    if [ -e /ctrl/stop ]; then
        echo "[supervise] drapeau /ctrl/stop détecté -> arrêt propre du LLM"
        kill -TERM "$CHILD" 2>/dev/null
        wait "$CHILD" 2>/dev/null
        # On s'assure que tout est bien arrêté avant de rendre le GPU.
        exit 0
    fi
    sleep 2
done

wait "$CHILD"
exit $?
