#!/usr/bin/env bash
# Orchestratore di spawn dei watcher cognitivi.
#   spawn.sh start <transcript-jsonl> [<repo-cwd>]   → avvia i daemon
#   spawn.sh status                                  → mostra quali girano
#   spawn.sh stop                                    → termina tutti
#
# Ogni daemon è nohup-detached e scrive il PID in ~/.claude-cognitive-alerts/.pids/

set -uo pipefail

WATCHER_DIR="$HOME/.claude/cognitive-watchers"
ALERT_DIR="$HOME/.claude-cognitive-alerts"
PID_DIR="$ALERT_DIR/.pids"
LOG_DIR="$ALERT_DIR/.logs"
mkdir -p "$PID_DIR" "$LOG_DIR"

WATCHERS=(inhibit error cleanup)

cmd_start() {
    local TRANSCRIPT="${1:?usage: spawn.sh start <transcript> [<repo-cwd>]}"
    local REPO_CWD="${2:-$PWD}"

    # Evita doppio spawn
    for w in "${WATCHERS[@]}"; do
        if [[ -f "$PID_DIR/$w.pid" ]] && kill -0 "$(cat "$PID_DIR/$w.pid")" 2>/dev/null; then
            echo "  ! $w già attivo (PID $(cat "$PID_DIR/$w.pid")) — skip"
            continue
        fi

        case "$w" in
            inhibit|error)
                ARGS=("$TRANSCRIPT")
                ;;
            cleanup)
                ARGS=("$REPO_CWD")
                ;;
        esac

        nohup bash "$WATCHER_DIR/$w-watcher.sh" "${ARGS[@]}" > "$LOG_DIR/$w.log" 2>&1 &
        echo $! > "$PID_DIR/$w.pid"
        echo "  ✓ $w spawned (PID $!)"
    done
}

cmd_status() {
    for w in "${WATCHERS[@]}"; do
        if [[ -f "$PID_DIR/$w.pid" ]] && kill -0 "$(cat "$PID_DIR/$w.pid")" 2>/dev/null; then
            echo "  ✓ $w alive (PID $(cat "$PID_DIR/$w.pid"))"
        else
            echo "  ✗ $w not running"
        fi
    done
    echo
    echo "Alert pendenti:"
    shopt -s nullglob
    local pending=("$ALERT_DIR"/*.alert)
    if (( ${#pending[@]} == 0 )); then
        echo "  (nessuno)"
    else
        for f in "${pending[@]}"; do echo "  • $(basename "$f")"; done
    fi
}

cmd_stop() {
    for w in "${WATCHERS[@]}"; do
        if [[ -f "$PID_DIR/$w.pid" ]]; then
            PID=$(cat "$PID_DIR/$w.pid")
            if kill -0 "$PID" 2>/dev/null; then
                kill "$PID" 2>/dev/null
                echo "  ✓ killed $w (PID $PID)"
            fi
            rm -f "$PID_DIR/$w.pid"
        fi
    done
}

case "${1:-status}" in
    start)  shift; cmd_start "$@" ;;
    status) cmd_status ;;
    stop)   cmd_stop ;;
    *)      echo "usage: $0 {start <transcript> [<cwd>] | status | stop}" >&2; exit 1 ;;
esac
