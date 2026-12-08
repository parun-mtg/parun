# Worldwake census

The Worldwake (WWK) cards not yet in the pool, and which wait on a
capability. Derived 2026-12-08 from MTGJSON's set list (AllPrintings
5.3.0+20261206) against `data/cards/` at e89e1128 (census #11548, tracker
#11547). The set list is `data/decks/sets/wwk/all.txt`, which the suite
reads, so every card of the set stays in the pool.

WWK has 145 whole card names, all `normal` and single-faced. The census
counted 118 missing.

| Place | Cards |
| --- | --- |
| Translated (census PR) | 22 |
| Batches #11550 through #11554 | 94 |
| Capability issue #11549 | 2 (1 issue) |

- Trend: the first dry run translated 22 of the 118 missing (38 translations
  counting 16 WWK cards already in the pool); 2 cards (1 issue) needed a
  capability: #11549 Comet Storm and Strength of the Tajuru.
- Batch 1: none. Every shape the rejected cards needed had a pool writer
  (Multikicker counts, quest counters, landfall "instead", trap alternative
  costs, Zendikons, manlands, Ally triggers), so the five name runs were
  unblocked beyond the census. No missing card was keyword-only.

## Decks

None is committed: decks are optional, so `data/decks/sets/wwk/` holds only
the set list, 145 names.

## How it went

Finished 2026-12-08.

| Route | Cards | PRs |
| --- | --- | --- |
| Translated (census) | 22 | #11555 |
| Batches | 94 | #11561 (19), #11557 (19), #11559 (19), #11560 (19), #11558 (18) |
| Behind a capability | 2 | below |

- Census trend: the first dry run translated 22 of the 118 missing; 2
  needed a capability. No batch overturned a verdict: every batch added all
  its cards with today's DSL, with no remainder.
- Capability issues, hardest first: #11549 Comet Storm and Strength of the
  Tajuru (#11556), a slot of exactly one plus the times kicked.
- Filed along the way: nothing.
- Audits: 1 of 1 capability PRs; 0 found rules defects. #11556 was audited
  (codec shape and `Target.hs`): two low observations, an unwinnable kicker
  prompt when recipients are short and no unkicked scenario, neither a
  rules divergence. #11561 was reviewed inline (an additive renderer arm for
  "enters tapped"); the census and the other four batches were card data and
  scenarios, and were skipped. Each is recorded on #11547.
- Models: the census and the capability on Opus (`claude-opus`); the five
  batches on Sonnet (`claude-sonnet`). Effort was not recorded.
- Cost, each PR's `Cost:` line summed over the 7 unit PRs: 139.5M cache
  read, 1.82M cache write, 693k output, 1240 turns, ~243 session-minutes
  (#11555 23, #11556 14.5, #11561 76, #11557 30, #11559 35, #11560 34,
  #11558 30). The finish unit's is on its own PR. Wall clock: not recorded
  for the run as a whole. Weekly quota: not recorded.
- Owner review:
  - #11556: `SlotCount`'s wire shape changed (`UpToComputed` became
    `Computed`).
