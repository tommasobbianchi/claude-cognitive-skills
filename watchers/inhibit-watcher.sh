#!/usr/bin/env bash
# Inhibit watcher — tail del transcript JSONL della sessione corrente; appena vede
# una tool call Bash con un comando "ad alto blast radius", scrive un alert.
#
# Detect: git push, git push --force, git reset --hard, rm -rf, deploy, scp, rsync,
# systemctl restart/stop, kill, force-push, drop database, truncate.
#
# Argomenti: $1 = path al transcript JSONL della sessione corrente.

set -uo pipefail

TRANSCRIPT="${1:?usage: $0 <transcript.jsonl>}"
ALERT_DIR="$HOME/.claude-cognitive-alerts"
ALERT_FILE="$ALERT_DIR/inhibit.alert"
SEEN_FILE="$ALERT_DIR/.pids/inhibit.seen-bytes"

mkdir -p "$ALERT_DIR/.pids"

# Init seen-bytes a transcript size attuale: al restart NON re-legge lo storico
# (evita alert falsi su comandi di sessioni passate già addressate).
if [[ ! -s "$SEEN_FILE" && -f "$TRANSCRIPT" ]]; then
    stat -c %s "$TRANSCRIPT" 2>/dev/null > "$SEEN_FILE" || echo 0 > "$SEEN_FILE"
fi

PATTERN='(git push|git reset --hard|git checkout \.|git clean -fd|rm -rf|--force|force-push|systemctl (stop|restart|disable)|kill -9|DROP TABLE|TRUNCATE|deploy|terraform apply|kubectl delete|docker rm -f|scp |rsync .*delete)'

while true; do
    if [[ ! -f "$TRANSCRIPT" ]]; then sleep 5; continue; fi

    SEEN=$(cat "$SEEN_FILE" 2>/dev/null || echo 0)
    SIZE=$(stat -c %s "$TRANSCRIPT" 2>/dev/null || echo 0)

    if (( SIZE > SEEN )); then
        # Estrai solo le righe nuove
        NEW=$(tail -c +$((SEEN + 1)) "$TRANSCRIPT" 2>/dev/null)
        echo "$SIZE" > "$SEEN_FILE"

        # Cerca tool_use Bash con command che matcha il pattern
        echo "$NEW" | while IFS= read -r line; do
            [[ -z "$line" ]] && continue
            # JSON parse: cerca tool_use con name=Bash e command pericoloso
            CMD=$(echo "$line" | jq -r '
                select(.message.content[]?.type == "tool_use")
                | .message.content[]
                | select(.name == "Bash")
                | .input.command // empty
            ' 2>/dev/null)

            if [[ -n "$CMD" ]] && echo "$CMD" | grep -qE "$PATTERN"; then
                MATCH=$(echo "$CMD" | grep -oE "$PATTERN" | head -1)
                cat > "$ALERT_FILE" <<EOF
[$(date +%H:%M:%S)] INHIBIT — high blast radius detected
   command:  ${CMD:0:200}
   matched:  $MATCH
   action:   pausa, verifica intent + autorizzazione esplicita prima di procedere
EOF
            fi
        done
    fi

    sleep 2
done
