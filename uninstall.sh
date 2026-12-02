#!/usr/bin/env bash
# Disinstalla claude-cognitive-skills:
#   - termina watcher in background
#   - rimuove skill, watcher, hook script
#   - rimuove hook entry da settings.json (additivo inverse)
#   - lascia alert/log/audit per ispezione (rm manuale se vuoi)

set -euo pipefail

CLAUDE_HOME="${CLAUDE_HOME:-$HOME/.claude}"
SKILLS_DIR="$CLAUDE_HOME/skills"
WATCHERS_DIR="$CLAUDE_HOME/cognitive-watchers"
SETTINGS="$CLAUDE_HOME/settings.json"
HOOK_PATH="$WATCHERS_DIR/post-tool-hook.sh"

# Stop watcher se attivi
if [[ -x "$WATCHERS_DIR/spawn.sh" ]]; then
    "$WATCHERS_DIR/spawn.sh" stop 2>/dev/null || true
fi

# Rimuovi skill
for skill in cognitive-flow goal-stack inhibit self-monitor error-check \
             outcome-eval cleanup-check calibrate handoff-audit \
             cognitive-spawn cognitive-stop \
             codemap ai-intuition ontology-guardrails; do
    rm -rf "$SKILLS_DIR/$skill"
done
echo "  ✓ skills removed"

# Rimuovi watcher dir
rm -rf "$WATCHERS_DIR"
echo "  ✓ watchers removed"

# Unregister hook da settings.json
if [[ -f "$SETTINGS" ]] && command -v jq >/dev/null 2>&1; then
    cp "$SETTINGS" "$SETTINGS.bak-uninstall-$(date +%Y%m%d-%H%M%S)"
    jq --arg cmd "$HOOK_PATH" '
        .hooks.PostToolUse = (
            (.hooks.PostToolUse // [])
            | map(select((.hooks[]?.command // "") != $cmd))
        )
    ' "$SETTINGS" > "$SETTINGS.new"

    if jq empty "$SETTINGS.new" >/dev/null 2>&1; then
        mv "$SETTINGS.new" "$SETTINGS"
        echo "  ✓ hook unregistered from settings.json"
    else
        rm -f "$SETTINGS.new"
        echo "  ! jq edit failed; settings.json unchanged" >&2
    fi
fi

echo
echo "Lasciati per ispezione (rm manuale se vuoi):"
echo "  ~/.claude-cognitive-alerts/   (alert pendenti + .delivered.* audit + .logs)"
echo
echo "✓ uninstall complete"
