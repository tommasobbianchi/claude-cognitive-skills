---
name: error-check
description: Error detection + post-error slowing (ACC). Invocala immediatamente quando hai appena commesso un errore — exit code !=0, exception, output inatteso, contraddizione con un'asserzione precedente, l'utente segnala uno sbaglio. Use right after detecting your own mistake to STOP, diagnose root cause, prevent the same class of error within the same session. Triggers anche su "hai sbagliato", "no, non è così", "non hai capito", reazione frustrata dell'utente.
---

# Error-Check — ACC (rilevamento errori + post-error slowing)

**Principio**: dopo un errore tuo, il sistema cognitivo umano rallenta e diventa più cauto sul prossimo task simile (post-error slowing). Tu devi fare lo stesso. Niente "ah ok, riprovo subito uguale".

1. **Riconosci l'errore esplicitamente** in 1 frase: cosa è andato storto, in cosa hai sbagliato.
2. **Causa radice**: assunzione errata? salto di verifica? regola violata? In quale layer (P0/P1/P2/P3)?
3. **Pattern**: questa è la prima volta nella sessione, o l'ho già fatto? Se ripetuto → c'è un'abitudine sbagliata, non un caso.
4. **Rallenta sul prossimo passo simile**: se il prossimo task è dello stesso tipo, aggiungi un check esplicito che catturi quella classe di errore.
5. **Memoria**: se vale per il futuro, salva come feedback memory (auto-memory + Forgetful) — non solo nel turno corrente.

Output: 2-3 frasi all'utente, onesto, niente difensivismo, niente "ah piccola disattenzione".
