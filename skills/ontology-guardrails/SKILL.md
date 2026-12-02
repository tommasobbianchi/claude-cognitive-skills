---
name: ontology-guardrails
description: Design domain guardrails for an agent or MCP — agree the glossary, model types and relations, then place deterministic checks before and after tool calls (hooks, Pydantic, SHACL/SPARQL). Use when building or hardening an agent loop, MCP tool, hook set or pipeline where a well-formed call can still break domain rules. Triggers on "guardrail", "ontology", "ontologia", "glossary", "glossario", "domain rules", "regole di dominio", "validate tool call", "new MCP", "nuovo MCP", "harden the MCP".
---

# Ontology guardrails

Source of the method: Frank Coyle, "Ontologies as Guardrails for Agents" (AI Engineer, 2026),
https://www.youtube.com/watch?v=438fSpJ-FjE. This file is an operational distillation, not a transcript.

## Core claim

The model is probabilistic; the domain is not. A tool call can be syntactically valid and still
wrong for the domain (wrong printer, wrong patient, wrong unit, a state transition that is not
allowed). So: probabilistic reasoning inside, logical constraints outside. The constraints must be
deterministic code or declarative rules, never another prompt asking the model to behave.

## When to use

- Designing or reviewing an MCP server, agent loop, hook set, or automation that acts on real
  things (printers, scanners, CAD, clinical or billing data).
- A tool was called correctly and still did the wrong thing.
- Two components, or two people, use the same word for different things.

Skip it for throwaway scripts and pure read-only exploration.

## The ladder (climb only as far as the problem needs)

Do the steps in order. Do not start at step 5.

### 1. Glossary (taxonomy)

The "is a hot dog a sandwich?" step: settle what the words mean before modelling anything.

- List the domain terms the tools and the user actually use. Sources: top-down (the domain expert,
  i.e. the user) and bottom-up (terms found in logs, requests, existing code, file names).
- For each term: one-line definition, synonyms mapped to ONE canonical name, and the nearest
  neighbouring term it must not be confused with.
- Flag every term whose definition is contested or guessed. Ask the user about those; do not decide
  silently.
- Deliverable: `GLOSSARY.md` (or a section of the project README).

### 2. Reuse before inventing

Before coining names, check established vocabularies and borrow terms that fit:

- schema.org (orders, people, organisations, products, generic things)
- FOAF (people and their links)
- SKOS (concept schemes, broader/narrower, labels and synonyms)
- PROV-O (provenance: entity, activity, agent)
- ODRL (permissions, prohibitions, policy)
- Domain standards where they exist (e.g. DICOM / HL7 FHIR terms for clinical data, G-code /
  Klipper object names for printers).

Borrow the term and its meaning; do not import a whole ontology to use three words.

### 3. Ontology (types and relations)

- Classes with a hierarchy (subclass = "is a kind of"). Keep it shallow.
- Properties with a domain and a range: "X orders Y" implies X is a Customer and Y is a Product.
  This is what lets a checker infer and reject.
- Mark property characteristics only where they earn a check: transitive (located-in), inverse
  (orders / orderedBy), functional (exactly one value; two values means a conflict or the same
  entity under two names).
- Relations are first-class: a relation can carry its own metadata (who asserted it, when, from
  which source). Use that for provenance.

Implementation choice, cheapest first:

1. Python types: Pydantic models, enums, Literal, validators. Default for a single MCP or service.
2. JSON Schema on tool inputs and outputs.
3. RDF/RDFS/OWL with SHACL shapes and SPARQL queries (rdflib + pySHACL). Only when several systems
   share the data, or inference across relations is actually needed.

### 4. Knowledge graph (facts)

The instances: this printer, this spool, this clinic, this order. Store them where a checker can
query them (a table, a JSON registry, or a triple store). Record provenance for each fact: source,
time, who or what asserted it.

### 5. Guardrails (enforcement)

Treat the agent loop as a data flow and put checks on the edges between steps, not inside the prompt:

| Point in the loop | Check | Typical tool |
|---|---|---|
| User prompt arrives | scope, missing required context | UserPromptSubmit hook |
| Before a tool runs | input shape AND domain legality (does this entity exist, is this transition allowed, is this value in range for this machine) | PreToolUse hook, Pydantic model on the tool input, SHACL shape |
| After a tool runs | result shape and semantics (does the output mean what the domain says it should) | PostToolUse hook, Pydantic on output, SPARQL ASK / registry lookup |
| Before the answer | claims are backed by a recorded fact | query against the facts + provenance |

Four kinds of check, do not mix them up:

- Well-formed? field types, regex, enums (Pydantic / JSON Schema).
- Right shape? required relations, min/max counts (SHACL, or model validators).
- True? the claim matches a stored fact (SPARQL ASK, or a lookup).
- Allowed? policy rules (SWRL / ODRL, or plain if-rules in a hook).

A failed check must block or return a precise error naming the violated rule, so the model can
correct itself. Never silently coerce.

Claude Code hook names and payloads change between versions: read the current hooks documentation
before writing one, and test the hook with a deliberately bad call.

## Output of this skill

For the project at hand, produce:

1. Glossary with canonical names, synonyms, contested terms flagged.
2. Type/relation model at the cheapest level that works (state which level and why).
3. A guardrail table: loop point, rule, mechanism, what happens on failure.
4. For each guardrail, one negative test: a call that is well-formed but violates the rule, and the
   observed rejection.

## Rules of thumb

- A guardrail that has never been seen rejecting a bad call does not count as existing.
- If a rule cannot be written as code or a declarative constraint, it is not yet a rule: go back to
  the glossary.
- One canonical name per thing across tools, logs, and file names.
- Prefer one validation layer in the tool itself (works for every client) and add hooks for what is
  specific to the agent session.
- Scale the formalism to the stakes: Pydantic for a printer MCP; full shapes, policy and provenance
  for clinical or billing data.
