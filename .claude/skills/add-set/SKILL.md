---
name: add-set
description: Orchestrate adding one set's cards to the pool; the set code given, else the next unticked set on #6476, or on #8355 with "supplemental".
argument-hint: "[CODE | supplemental] [overrides for this run]"
disable-model-invocation: true
---

Orchestrate a set per `docs/agents/orchestrating.md` and
`docs/agents/set-by-set.md`; read both first. You are the orchestrator.

Arguments: $ARGUMENTS

- A leading set code names the set; its ladder is the one listing it: #6476
  for an MTGJSON `expansion` or `core` set, #8355 for any other.
- A leading `supplemental` takes the first unticked set on #8355's list, in
  the order listed. With neither, take the first unticked set on #6476's.
- If an open tracker for that set already exists, resume it from its
  sub-issues and run record instead of opening another. Find it per
  `docs/agents/orchestrating.md`, "The procedure", step 1: by search or the
  ladder's tick-list link, never by the ladder's sub-issues.
- Any other text overrides the docs for this run only; record it on the
  tracker.
