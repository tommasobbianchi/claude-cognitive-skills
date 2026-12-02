#!/usr/bin/env bash
# claude-cognitive-skills installer — idempotente.
#
# Copia skill + watcher + hook nei path Claude Code, patcha settings.json (additivo).
# Backup automatico di settings.json in .bak-cognitive-<timestamp>.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLAUDE_HOME="${CLAUDE_HOME:-$HOME/.claude}"

SKILLS_DIR="$CLAUDE_HOME/skills"
WATCHERS_DIR="$CLAUDE_HOME/cognitive-watchers"
ALERTS_DIR="$HOME/.claude-cognitive-alerts"
SETTINGS="$CLAUDE_HOME/settings.json"

# --------------------------------------------------------------- deps check --

for cmd in bash jq; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "✗ missing dependency: $cmd" >&2
        echo "  apt install $cmd  (Debian/Ubuntu)" >&2
        exit 1
    fi
done

# --------------------------------------------------------------- skill copy --

mkdir -p "$SKILLS_DIR" "$WATCHERS_DIR" "$ALERTS_DIR/.pids" "$ALERTS_DIR/.logs"

for skill in cognitive-flow goal-stack inhibit self-monitor error-check \
             outcome-eval cleanup-check calibrate handoff-audit \
             cognitive-spawn cognitive-stop \
             codemap ai-intuition ontology-guardrails; do
    SRC="$REPO_ROOT/skills/$skill"
    DST="$SKILLS_DIR/$skill"
    if [[ -d "$SRC" ]]; then
        mkdir -p "$DST"
        cp "$SRC/SKILL.md" "$DST/SKILL.md"
        echo "  ✓ skill: $skill"
    else
        echo "  ! missing source: $SRC" >&2
    fi
done

# --------------------------------------------------------------- watchers ---

cp "$REPO_ROOT/watchers/"*.sh "$WATCHERS_DIR/"
cp "$REPO_ROOT/hooks/post-tool-hook.sh" "$WATCHERS_DIR/"
chmod +x "$WATCHERS_DIR/"*.sh
echo "  ✓ watchers + hook copied to $WATCHERS_DIR"

# --------------------------------------------------------------- settings.json patch

if [[ ! -f "$SETTINGS" ]]; then
    echo '{}' > "$SETTINGS"
fi

# Backup
BACKUP="$SETTINGS.bak-cognitive-$(date +%Y%m%d-%H%M%S)"
cp "$SETTINGS" "$BACKUP"
echo "  ✓ backup: $BACKUP"

HOOK_PATH="$WATCHERS_DIR/post-tool-hook.sh"

# Check se già presente
if jq -e --arg cmd "$HOOK_PATH" '
    .hooks.PostToolUse // []
    | map(.hooks[]?.command)
    | flatten
    | any(. == $cmd)
' "$SETTINGS" >/dev/null 2>&1; then
    echo "  ✓ hook already registered in settings.json — skip patch"
else
    jq --arg cmd "$HOOK_PATH" '
        .hooks //= {} |
        .hooks.PostToolUse //= [] |
        .hooks.PostToolUse += [{
            "matcher": "Bash|Edit|Write|Task",
            "hooks": [{ "type": "command", "command": $cmd, "timeout": 3 }]
        }]
    ' "$SETTINGS" > "$SETTINGS.new"

    if jq empty "$SETTINGS.new" >/dev/null 2>&1; then
        mv "$SETTINGS.new" "$SETTINGS"
        echo "  ✓ settings.json patched (hook registered)"
    else
        echo "  ✗ jq produced invalid JSON — backup preserved at $BACKUP" >&2
        rm -f "$SETTINGS.new"
        exit 1
    fi
fi

# --------------------------------------------------------------- done --------

echo
echo "════════════════════════════════════════════════════════════════"
echo "  ✓ claude-cognitive-skills installed"
echo "════════════════════════════════════════════════════════════════"
echo
echo "Avvio in una sessione Claude Code:"
echo "  /cognitive-spawn       # avvia i 3 watcher in background"
echo "  /cognitive-stop        # termina i watcher"
echo "  /cognitive-flow        # vedi l'orchestrazione completa"
echo
echo "Verifica manuale:"
echo "  ~/.claude/cognitive-watchers/spawn.sh status"
echo
echo "Disinstalla:"
echo "  $REPO_ROOT/uninstall.sh"
