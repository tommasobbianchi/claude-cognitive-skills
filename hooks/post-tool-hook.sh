#!/usr/bin/env bash
# PostToolUse hook che consegna al modello gli alert prodotti dai watcher cognitivi
# in background. Exit 2 + stderr → il testo entra come "feedback dal hook" nel prompt
# del modello al turno successivo, forzando la presa in carico prima di proseguire.
#
# Idempotente: ogni alert consegnato viene rinominato in *.alert.delivered.<ts> per
# audit, in modo che la prossima invocazione non lo ri-consegni.

set -uo pipefail

ALERT_DIR="$HOME/.claude-cognitive-alerts"

shopt -s nullglob
ALERTS=("$ALERT_DIR"/*.alert)

# Niente alert → silenzio, exit 0 (il hook non interferisce).
if (( ${#ALERTS[@]} == 0 )); then
    exit 0
fi

{
    echo "════════════════════════════════════════════════════════════════"
    echo "  🧠 COGNITIVE WATCHERS — ${#ALERTS[@]} alert pendente/i"
    echo "════════════════════════════════════════════════════════════════"
    for f in "${ALERTS[@]}"; do
        echo
        cat "$f"
        # Consegna: rinomina con timestamp per audit, non rimuovere.
        mv -- "$f" "${f}.delivered.$(date +%s)"
    done
    echo
    echo "STOP. Leggi ogni alert, applica la skill cognitiva corrispondente,"
    echo "poi continua. Non saltare l'alert."
    echo "════════════════════════════════════════════════════════════════"
} >&2

exit 2
