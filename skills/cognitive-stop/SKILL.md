---
name: cognitive-stop
description: Termina i watcher cognitivi in background (inhibit, error, cleanup) lanciati da /cognitive-spawn. Invoca a fine sessione di lavoro intensiva, prima di un compact, o quando vuoi disattivare il monitoring. Triggers: "/cognitive-stop", "ferma watchers", "spegni monitoring cognitivo", "stop sentinels".
---

# Cognitive-Stop

Spegne i daemon dei watcher cognitivi.

```bash
~/.claude/cognitive-watchers/spawn.sh stop
```

Termina i PID registrati in `~/.claude-cognitive-alerts/.pids/`, lascia intatti:

- alert già consegnati in `*.alert.delivered.<ts>` (audit trail)
- log dei daemon in `~/.claude-cognitive-alerts/.logs/`
- il hook PostToolUse registrato in `~/.claude/settings.json` (resta attivo, ma senza watcher non produce alert)

Per disinstallare completamente (rimuovere anche il hook), vedi il README del repo.
