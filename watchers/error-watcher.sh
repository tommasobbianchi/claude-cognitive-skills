#!/usr/bin/env bash
# Error watcher — tail del transcript; rileva tool_result con is_error=true o exit_code != 0
# nel contenuto dell'output. Scrive un alert affinché il main si fermi (post-error slowing).

set -uo pipefail

TRANSCRIPT="${1:?usage: $0 <transcript.jsonl>}"
ALERT_DIR="$HOME/.claude-cognitive-alerts"
ALERT_FILE="$ALERT_DIR/error.alert"
SEEN_FILE="$ALERT_DIR/.pids/error.seen-bytes"

mkdir -p "$ALERT_DIR/.pids"

# Init seen-bytes a transcript size attuale: al restart NON re-legge lo storico
# (evita alert falsi su tool errors di sessioni passate già addressate).
if [[ ! -s "$SEEN_FILE" && -f "$TRANSCRIPT" ]]; then
    stat -c %s "$TRANSCRIPT" 2>/dev/null > "$SEEN_FILE" || echo 0 > "$SEEN_FILE"
fi

while true; do
    if [[ ! -f "$TRANSCRIPT" ]]; then sleep 5; continue; fi
    SEEN=$(cat "$SEEN_FILE" 2>/dev/null || echo 0)
    SIZE=$(stat -c %s "$TRANSCRIPT" 2>/dev/null || echo 0)

    if (( SIZE > SEEN )); then
        NEW=$(tail -c +$((SEEN + 1)) "$TRANSCRIPT" 2>/dev/null)
        echo "$SIZE" > "$SEEN_FILE"

        echo "$NEW" | while IFS= read -r line; do
            [[ -z "$line" ]] && continue
            IS_ERR=$(echo "$line" | jq -r '
                select(.message.content[]?.type == "tool_result")
                | .message.content[]
                | select(.type == "tool_result" and .is_error == true)
                | .content[0].text // "error" // empty
            ' 2>/dev/null | head -c 300)

            if [[ -n "$IS_ERR" ]]; then
                cat > "$ALERT_FILE" <<EOF
[$(date +%H:%M:%S)] ERROR — tool returned is_error=true
   output:  ${IS_ERR:0:200}
   action:  diagnostica causa radice + post-error slowing; non riprovare meccanicamente
EOF
            fi
        done
    fi

    sleep 2
done
