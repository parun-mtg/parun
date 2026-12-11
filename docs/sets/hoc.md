# The Hobbit Eternal census

The Hobbit Eternal (HOC) cards not yet in the pool. Derived 2026-12-07 from
MTGJSON's set list (AllPrintings in `_scratch/`) against `origin/main` at
4b1c87ba (tracker #11378, census #11379). HOC is the eternal companion of The Hobbit (HOB,
`docs/sets/hob.md`). The set list `data/decks/sets/hoc/all.txt` is committed by
the finish unit, since `DecksSpec` fails while any name is missing.

HOC has 117 card names, all single-faced; 29 were in the pool, 88 missing.

| Place | Cards |
| --- | --- |
| Translated (census PR) | 12 |
| Name-run batches #11380 through #11383 | 76 |

- Trend: the first dry run translated 12 of the 88 missing.
- Scenarios added: Hithlain Knots, Dáin of the Ancient Halls, and each of
  Aragorn, the Uniter's four triggers.

## How it went

Finished 2026-12-07.

| Route | Cards | PRs |
| --- | --- | --- |
| Translated (census) | 12 | #11387 |
| Batches | 74 | #11403, #11404, #11399, #11400 |
| Behind a capability | 2, plus 0 from other sets | below |

- Census trend: the first dry run translated 12 of the 88 missing; 2 needed
  a capability.
- Capability issues, as filed: #11398 Orcish Bowmasters (#11405), #11402
  Celeborn the Wise (#11410).
- Filed along the way: #11416 (the drawer half of the draw-step exemption
  unproven, fixed by #11419).
- Audits: 2 of 2 capability PRs; 0 found rules defects.
  - #11405: no rules defect; a proof gap, #11416.
  - #11410: no defect.
- Cost: the PRs' `Cost:` lines summed (#11387, #11403, #11404, #11399,
  #11400, #11405, #11410, #11419): 996 turns, 135.7M cache read, 1.19M cache
  write, 473k output. Wall clock ~3h45m, from the tracker's
  opening (10:16 UTC) to the last merge (#11419, 14:02 UTC).
- Owner review:
  - #11405: a `docs/decisions/` entry and a `turnBased` field on `Drew`.
