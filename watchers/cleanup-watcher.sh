#!/usr/bin/env bash
# Cleanup watcher — periodic check (60s):
#   - working tree del cwd passato come arg → dirty per >10 min senza commit?
#   - /tmp files con pattern "test-*", "*.pid", "spacemouse-*" più vecchi di 30 min
#   - processi orphan lanciati da claude (heuristic)
#
# Alert se uno dei check fallisce.

set -uo pipefail

REPO_DIR="${1:?usage: $0 <repo-cwd>}"
ALERT_DIR="$HOME/.claude-cognitive-alerts"
ALERT_FILE="$ALERT_DIR/cleanup.alert"
mkdir -p "$ALERT_DIR/.pids"

DIRTY_THRESHOLD_SEC=600   # 10 min

while true; do
    PROBLEMS=()

    # 1) working tree dirty da troppo tempo
    if [[ -d "$REPO_DIR/.git" ]]; then
        DIRTY=$(cd "$REPO_DIR" && git status --porcelain 2>/dev/null)
        if [[ -n "$DIRTY" ]]; then
            # Età del file modificato più vecchio fra quelli dirty (escluso untracked-only)
            OLDEST_AGE=$(cd "$REPO_DIR" && git status --porcelain | awk '$1 ~ /^[MAD]/ {print $2}' | while read f; do
                [[ -f "$f" ]] && stat -c %Y "$f" 2>/dev/null
            done | sort -n | head -1)
            if [[ -n "$OLDEST_AGE" ]]; then
                AGE_SEC=$(( $(date +%s) - OLDEST_AGE ))
                if (( AGE_SEC > DIRTY_THRESHOLD_SEC )); then
                    PROBLEMS+=("working tree $REPO_DIR dirty da ${AGE_SEC}s ($(echo "$DIRTY" | head -3))")
                fi
            fi
        fi
    fi

    # 2) temp files stantii (con allowlist per file di altri progetti)
    IGNORE_FILE="$ALERT_DIR/.ignore-tmp"
    STALE_TMPS=$(find /tmp -maxdepth 2 -mmin +30 -type f \
        \( -name 'test-*' -o -name 'spacemouse-*' -o -name 'run_hc.py' -o -name 'tray.log' \) \
        2>/dev/null)
    if [[ -f "$IGNORE_FILE" ]]; then
        STALE_TMPS=$(echo "$STALE_TMPS" | grep -vFf "$IGNORE_FILE" 2>/dev/null)
    fi
    STALE_TMPS=$(echo "$STALE_TMPS" | head -5 | grep -v '^$')
    if [[ -n "$STALE_TMPS" ]]; then
        PROBLEMS+=("temp files stantii in /tmp: $(echo "$STALE_TMPS" | tr '\n' ' ')")
    fi

    if (( ${#PROBLEMS[@]} > 0 )); then
        {
            echo "[$(date +%H:%M:%S)] CLEANUP — ambiente non pulito:"
            for p in "${PROBLEMS[@]}"; do echo "   • $p"; done
            echo "   action: invoca /cleanup-check, valuta git status / rm /tmp residui"
        } > "$ALERT_FILE"
    fi

    sleep 60
done
