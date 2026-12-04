---
name: add-set
description: Orchestrate adding one set's cards to the pool; the next unticked set on #6476, or the set code given.
argument-hint: "[CODE] [overrides for this run]"
disable-model-invocation: true
---

Orchestrate a set per `docs/agents/orchestrating.md` and
`docs/agents/set-by-set.md`; read both first. You are the orchestrator.

Arguments: $ARGUMENTS

- A leading set code names the set. With none, take the first unticked set on
  #6476's ladder, in the order listed.
- If an open tracker for that set already exists under #6476, resume it from
  its sub-issues and run record instead of opening another.
- Any other text overrides the docs for this run only; record it on the
  tracker.
