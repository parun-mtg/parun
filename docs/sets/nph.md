# New Phyrexia census

The New Phyrexia (NPH) cards not yet in the pool, and which wait on a
capability. Derived 2026-12-07 from MTGJSON's set list (AllPrintings 5.3.0
dated 2026-12-06) against `data/cards/` at eb620c49 (census #11434, tracker
#11433). The set list is `data/decks/sets/nph/all.txt`, which the suite
reads, so every card of the set stays in the pool.

NPH has 170 whole card names from 175 printings, all `normal` (the five
basic lands have a second printing). 53 were in the pool; the census
counted 117 missing.

| Place | Cards |
| --- | --- |
| Translated (census PR) | 41 |
| Batch 1 #11436 | 5 |
| Name runs #11437 through #11440 | 68 |
| Capability issues #11441 through #11443 | 3 (3 issues) |

- Trend: the first dry run translated 41 of the 117 missing; 3 cards (3
  issues) needed a capability.
- Batch 1 (#11436, 5 cards) held the one shape no pool card wrote: the
  Shrines' upkeep-or-cast charge trigger. The four name runs did not use
  it, so none was blocked.
- No keyword-only card was missing; `parun ingest` wrote and restamped
  nothing.

## Decks

None is committed: decks are optional, so `data/decks/sets/nph/` holds only
the set list, 170 names.

## How it went

Finished 2026-12-07.

| Route | Cards | PRs |
| --- | --- | --- |
| Translated (census) | 41 | #11444 |
| Batches | 73 | #11445 (5), #11452 (17), #11453 (17), #11451 (17), #11456 (17) |
| Behind a capability | 3 | below |

- Census trend: the first dry run translated 41 of the 117 missing; 3
  needed a capability. One verdict was overturned on reading: Chained
  Throatseeker was a batch card, not a capability.
- Capability issues, hardest first: #11443 Myr Superion (#11448), which
  added a spend restriction on the mana paying a spell's cost; #11442
  Bludgeon Brawl (#11446), which changed the `Equip` type and codec so the
  cost can be X, the artifact's mana value; #11441 Chancellor of the Annex
  (#11447), which needed no new capability, only a `MulliganSpec` case.
- Filed along the way: #11454 (a Bludgeon Brawl scenario whose creature and
  artifact had the same mana value), fixed in #11458.
- Audits: 2 of 3 capability PRs; 0 found rules defects. #11446 and #11448
  were audited by Opus subagents. #11446's one test weakness became #11454.
  #11447, the census and the batches were card data and scenarios, and were
  skipped; #11453 was reviewed inline for two additive arms in
  `Oracle.Effect`. Each is recorded on #11433.
  - #11448: every cast path now takes the spend rule; face-down casts skip
    it (CR 708.2). Not filed: the `withSpendRules` call in
    `Resolve.Effect` is unexercised, and mana from a creature card off the
    battlefield would count as creature mana, as it already does for Inga
    and Esika; no pool card produces it.
- Deferred: the batches left 39 cards as unrendered markers (10 in #11451,
  14 in #11452, 15 in #11456; #11453 and #11445 not recorded). Surgical
  Extraction's basic-land exclusion has no negative scenario (#11456).
- Models: the census, the capabilities and the fix on Opus (`claude-opus`);
  the batches and this finish on Sonnet (`claude-sonnet`). Per PR:

  | PR | Unit | Cache read | Turns | Wall clock |
  | --- | --- | --- | --- | --- |
  | #11444 | census #11434 | 43.7M | 454 | 28 min |
  | #11445 | batch 1 #11436 | 4.4M | 51 | ~13 min |
  | #11447 | #11441 | 12.6M | 105 | 19 min |
  | #11446 | #11442 | 6.2M | not recorded | 17 min |
  | #11448 | #11443 | 6.6M | 63 | 21 min |
  | #11451 | #11439 | 17.8M | 125 | 26 min |
  | #11452 | #11437 | 25.2M | 158 | ~46 min |
  | #11453 | #11438 | 23.6M | 162 | ~48 min |
  | #11456 | #11440 | 24.7M | 169 | 65 min |
  | #11458 | fix #11454 | 2.2M | not recorded | 17 min |

- Cost: summed over the 10 unit PRs, 167.0M cache read and 1287 turns (two
  PRs' turns not recorded), as each tracker entry wrote it. The finish
  unit's is on its own PR. Wall clock about 4h for the run. Weekly quota:
  not recorded.
- Owner review: none. No `docs/decisions.md` entry or wire-format change
  beyond #11446's `Equip` codec change.
