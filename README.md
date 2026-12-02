# claude-cognitive-skills

Architettura cognitiva per Claude Code — sottosistemi di controllo (goal maintenance,
inhibitory control, monitoring, error detection, outcome evaluation, metacognition,
cleanup) ispirati alle strutture funzionali del cervello umano (DLPFC, ACC, OFC, rIFG),
implementati come **skill** + **bash watcher in background** + **PostToolUse hook** che
trasporta gli alert dei watcher al modello prima del prossimo tool call.

> **Motivazione**: gli LLM, anche i più capaci, non hanno sottosistemi di controllo
> dedicati. La "vigilanza" che vedi è abitudine instillata col post-training, non un
> circuito separato. Quando l'abitudine non scatta (fretta, caso edge, sequenza nuova),
> passa tutto: codice non testato, working tree sporco, consegne premature.
>
> Questo repo prova a colmare il gap a livello di harness (Claude Code), trattando le
> skill cognitive come moduli auto-attivabili e i watcher bash come *circuiti paralleli*
> che osservano e interrompono.

## Architettura in 30 secondi

```
                ┌─────────────────────────────────────────────┐
                │  ~/.claude-cognitive-alerts/                │
                │   ├── inhibit.alert                         │
                │   ├── error.alert                           │
                │   └── cleanup.alert                         │
                └─────────────────────────────────────────────┘
                  ▲ scrive                          │ legge + exit 2
                  │                                 ▼ (stderr → modello)
        ┌─────────┴────┐  ┌──────────┐  ┌──────────┐   ┌───────────────┐
        │ inhibit-     │  │ error-   │  │ cleanup- │   │  PostToolUse  │
        │ watcher.sh   │  │ watcher  │  │ watcher  │   │  hook         │
        │ (bash daemon)│  │ (bash)   │  │ (bash)   │   │  (bash)       │
        └──────────────┘  └──────────┘  └──────────┘   └───────────────┘
              │tail              │tail       │poll              │
              │ transcript       │ transcript│ git+/tmp         │ Bash/Edit/Write/Task
              ▼                  ▼           ▼                  ▼
        ┌──────────────────────────────┐  ┌────────────────────┐
        │   sessione transcript JSONL  │  │   MAIN: Claude     │
        │ (~/.claude/projects/*/...)   │  │   (il modello)     │
        └──────────────────────────────┘  └────────────────────┘
```

I watcher girano in background come daemon bash (nohup-detached, PID files in
`~/.claude-cognitive-alerts/.pids/`), zero costo token. Producono alert su file.
Il hook PostToolUse legge gli alert prima di ogni tool call mutativo (Bash, Edit, Write,
Task), exit 2 + stderr → l'alert arriva al modello come system-reminder e *forza* la
presa in carico prima di proseguire.

## Le 11 skill di controllo

| Skill | Mappa cognitiva | Ruolo |
|---|---|---|
| [`goal-stack`](skills/goal-stack/SKILL.md) | DLPFC (hierarchical goal maintenance) | Gerarchia multilayer P0 globale / P1 sessione / P2 sub-task / P3 turno + priorità per i conflitti |
| [`inhibit`](skills/inhibit/SKILL.md) | rIFG (inhibitory control) | Pausa prima di azioni irreversibili / ad alto blast radius |
| [`self-monitor`](skills/self-monitor/SKILL.md) | ACC (online monitoring) | Sorveglianza durante l'esecuzione — detect loop, ripetizioni, deriva |
| [`error-check`](skills/error-check/SKILL.md) | ACC (error detection + post-error slowing) | Dopo un errore rilevato: causa radice + rallentamento del passo successivo |
| [`outcome-eval`](skills/outcome-eval/SKILL.md) | OFC + striatum (outcome evaluation) | Confronto atteso vs osservato dopo ogni azione concreta |
| [`cleanup-check`](skills/cleanup-check/SKILL.md) | (context-state hygiene) | Verifica working tree, /tmp, processi, file su nodi remoti |
| [`calibrate`](skills/calibrate/SKILL.md) | mPFC (metacognition / confidence) | Distingue OSSERVATO vs DEDOTTO vs PATTERN vs ASSUNTO nelle proprie affermazioni |
| [`handoff-audit`](skills/handoff-audit/SKILL.md) | ACC + OFC (pre-handoff gate) | Wrapper finale: scopo+deliverable, efficacia, cleanup, confidence, consegna |
| [`cognitive-flow`](skills/cognitive-flow/SKILL.md) | (orchestrator) | Definisce quale skill chiamare in quale fase (PRE/DURING/POST/PRE-handoff) |
| [`cognitive-spawn`](skills/cognitive-spawn/SKILL.md) | (executive control) | Avvia i watcher daemon all'inizio della sessione |
| [`cognitive-stop`](skills/cognitive-stop/SKILL.md) | (executive control) | Termina i watcher |

## Più due skill *generative* (v0.2.0)

Le 11 skill sopra sono **controllo**: ognuna fa una domanda di verifica su una singola
azione, già fatta o in procinto di essere fatta. Nessuna fa una domanda *generativa* sul
sistema nel suo insieme. Guarda il diagramma di `cognitive-flow` — PRE-task, DURING,
POST-action, PRE-handoff — non esiste una fase per "ora hai un modello: cosa predice?".

Queste due riempiono quel buco. Non sono ispirate a una struttura cerebrale e non
pretendono di esserlo: sono metodo di lavoro, in coppia.

| Skill | Ruolo |
|---|---|
| [`codemap`](skills/codemap/SKILL.md) | **Prima** di lavorare in un codebase che non modelli già: leggi ciò che gli autori hanno scritto sul proprio codice (README, ADR, log di findings, git log), poi la spina dorsale, poi enumera le *rotte* che un input può prendere e misura quale rotta prende ciascun input reale. Il risultato è un file su disco, non appunti in testa. È un cancello: la mappa esiste o non esiste. |
| [`ai-intuition`](skills/ai-intuition/SKILL.md) | **Dopo** la mappa, prima di scegliere il primo task: comprimi i particolari in *una* tesi e 3-6 direttrici, poi usale per **predire**. Una predizione va scritta su disco con `result: pending` *prima* del controllo — per un agente senza continuità fra turni, quella riga è l'unica prova che una predizione fosse tale e non una razionalizzazione a posteriori. |

Due avvertenze oneste:

- **`ai-intuition` non autorizza a dichiarare nulla di fatto.** Governa *dove guardare*,
  mai *cosa dichiarare verificato*. Una direttrice non controllata resta un'assunzione, e
  `calibrate` continua a valere su ogni affermazione.
- **`codemap`/`ai-intuition` sono in tensione con i tool che ottimizzano il contesto**
  (estrarre poche righe invece di leggere il file). Entrambe le posizioni sono corrette,
  per compiti diversi: l'estrazione serve quando sai già cosa cerchi, la comprensione
  quando è proprio quello che ti manca. La skill lo dice esplicitamente.

## Più una skill di progettazione: `ontology-guardrails`

Le skill sopra governano *come lavora* l'agente. Questa governa *cosa gli fai costruire*
quando l'oggetto del lavoro è a sua volta un agente, un server MCP o un hook: una tool call
può essere sintatticamente valida e violare comunque le regole del dominio.

| Skill | Ruolo |
|---|---|
| [`ontology-guardrails`](skills/ontology-guardrails/SKILL.md) | Glossario con un solo nome canonico per cosa → tipi e relazioni al livello più economico che funziona (Pydantic prima; RDF/SHACL/SPARQL solo se più sistemi condividono i dati) → controlli deterministici prima e dopo la tool call. Un guardrail conta solo dopo averlo visto rifiutare una chiamata ben formata ma illegale. |

Distillata dal talk di Frank Coyle, *Ontologies as Guardrails for Agents* (AI Engineer, 2026).

## Installazione

```bash
git clone https://github.com/tommasobbianchi/claude-cognitive-skills.git
cd claude-cognitive-skills
./install.sh                  # idempotente: copia skill+watcher+hook nei path Claude Code
```

L'installer:

1. Copia le 13 skill in `~/.claude/skills/`
2. Copia i watcher in `~/.claude/cognitive-watchers/`
3. Copia il hook in `~/.claude/cognitive-watchers/post-tool-hook.sh`
4. Patcha `~/.claude/settings.json` (additivo, backup automatico) per registrare il hook
   PostToolUse su `Bash|Edit|Write|Task`
5. Crea `~/.claude-cognitive-alerts/` con sotto-dir `.pids/` e `.logs/`

Dipendenze: `bash`, `jq` (per il patch di settings.json), `git`. Niente runtime Python o
Node addizionali.

## Uso

Dentro una sessione Claude Code, all'inizio di un task non triviale:

```
/cognitive-spawn
```

I 3 watcher (inhibit, error, cleanup) partono in background. Da quel momento ogni tool
call mutativo passa per il hook che injetta eventuali alert prodotti dai watcher.

Stato manuale:

```bash
~/.claude/cognitive-watchers/spawn.sh status
```

Fine sessione:

```
/cognitive-stop
```

Auto-start a session-start (opzionale): aggiungi un hook SessionStart in
`~/.claude/settings.json` che lancia `spawn.sh start` con il transcript della sessione
(il path arriva nel JSON stdin del hook come `transcript_path`).

## Disinstallazione

```bash
./uninstall.sh                # rimuove skill, watcher, hook, alert dir
                              # NON tocca settings.json — fa solo unregister del hook
```

## Verifica end-to-end

Test che ho usato durante lo sviluppo:

```bash
# 1) simula un alert
cat > ~/.claude-cognitive-alerts/test.alert <<'EOF'
[12:00:00] TEST — smoke test
EOF

# 2) esegui il hook standalone
~/.claude/cognitive-watchers/post-tool-hook.sh
echo "exit: $?"                # atteso: 2 + stderr formattato

# 3) verifica il rename
ls ~/.claude-cognitive-alerts/      # atteso: test.alert.delivered.<ts>
```

Dentro Claude Code: dopo `/cognitive-spawn`, fai una `Bash` qualunque — se ci sono alert
pendenti li vedi arrivare come system-reminder al turno successivo. Se non ci sono, il
hook è silenzioso (exit 0).

## Limiti onesti (cosa NON fa)

- **Non c'è hard interrupt mid-tool-call.** Il framework Claude Code v2.1.x non
  supporta interrupt programmatico durante l'esecuzione di un tool call: il hook
  PostToolUse scatta *dopo* il tool corrente. La granularità minima è "un tool call".
  Confronto neuroscientifico: gli ACC/OFC umani non interrompono mid-azione motoria, ma
  intervengono fra un'azione e la successiva — funziona comunque.
- **I watcher sono bash, non LLM.** Detect su pattern lessicale (regex su tool call,
  glob sul filesystem). Per check semantici (drift goal, calibrate "verified" senza
  supporto, red-team del codice) servirebbero sub-agent LLM, possibili come estensione.
- **No reali-time inter-session.** Sessioni Claude Code diverse non condividono questo
  stato — i watcher girano per sessione. Per teamwork agentico vedi `claude agents`
  experimental teams.

## Stato

`main` — aggiunge `ontology-guardrails` (vedi sopra). Nessuna modifica ai watcher, al hook o alle altre skill.

`v0.2.0` — aggiunge la coppia generativa `codemap` + `ai-intuition` (vedi sopra).
Nessuna modifica ai watcher, al hook o alle 11 skill di controllo.

`v0.1.0` — funzionante end-to-end su Linux + Claude Code 2.1.143.
Verificato: il hook intercetta un tool call e injetta gli alert; i 3 watcher girano
stabili come daemon; jq patch di settings.json non-distruttivo (backup .bak-cognitive-*).

## Crediti

Concezione architetturale: Tommaso Bianchi.
Sviluppato durante la sessione 2026-05-18 dopo una serie di failure mode dimostrati
(consegne non verificate, working tree lasciato sporco) che hanno motivato la necessità
di un'architettura di controllo strutturata.

## Licenza

MIT — vedi [LICENSE](LICENSE).
