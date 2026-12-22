---
name: add-set
description: Orchestrate adding one set's cards to the pool; the set code given, else the next unstarted set on #8355.
argument-hint: "[CODE] [overrides for this run]"
disable-model-invocation: true
---

Orchestrate a set per `docs/agents/orchestrating.md` and
`docs/agents/set-by-set.md`; read both first. You are the orchestrator.

Arguments: $ARGUMENTS

- A leading set code names the set; its ladder is the one listing it: #6476
  for an MTGJSON `expansion` or `core` set, #8355 for any other.
- Without one, take the first unticked set on #8355's list, in the order
  listed, that has no open tracker: another orchestrator may be running that
  one, so only its code resumes it.
- If an open tracker for the named set already exists, resume it from its
  sub-issues and run record instead of opening another. Find it per
  `docs/agents/orchestrating.md`, "The procedure", step 1: by search or the
  ladder's tick-list link, never by the ladder's sub-issues.
- Any other text overrides the docs for this run only; record it on the
  tracker.
