# Mirrodin Besieged census

The Mirrodin Besieged (MBS) cards not yet in the pool, and which wait on a
capability. Derived 2026-12-07 from MTGJSON's set list (AllPrintings
5.3.0+20261206) against `data/cards/` at 08e44d21 (census #11467, tracker
#11466). The set list is `data/decks/sets/mbs/all.txt`, which the suite
reads, so every card of the set stays in the pool.

MBS has 150 whole card names, all `normal`. 41 were in the pool; the census
counted 109 missing.

| Place | Cards |
| --- | --- |
| Translated (census PR) | 40 |
| Name runs #11468 through #11471 | 69 |
| Capability issues | 0 |

- Trend: the first dry run translated 39 of the 109 missing (Phyrexian
  Crusader, keyword-only, was hand-written after a renderer fix); none
  needed a capability.
- No batch 1: no shape new to the pool was needed by two MBS cards, so no
  name run was blocked.

## Decks

None is committed: decks are optional, so `data/decks/sets/mbs/` holds only
the set list, 150 names.

## How it went

Finished 2026-12-07.

| Route | Cards | PRs |
| --- | --- | --- |
| Translated (census) | 40 | #11473 |
| Batches | 69 | #11487 (17), #11490 (16), #11486 (17), #11489 (18), #11495 (1) |
| Behind a capability | 0 | below |

- Census trend: the first dry run translated 39 of the 109 missing; 0
  needed a capability.
- Capability issues: none planned. #11488 Mitotic Manipulation (#11495) was
  filed from batch #11469 as a capability, because its chosen-card
  `Shares Name` filter looked unframed under the CR 709.4a lint, and
  turned out to need only the card, its scenario and an author entry.
- Filed along the way: #11488 (above).
- Audits: 0 of 1 capability PRs; none found rules defects. No audit ran:
  every unit was card data, scenarios and renderer wording. The census
  (renderer-only `source/` change), #11469 (one additive `Oracle.Target`
  arm) and #11471 (one additive `Oracle.Trigger` wording) were reviewed
  inline. Each is recorded on #11466.
- Deferred: #11471 left 12 cards as unrendered markers; the other batches
  not recorded.
- Models: the census on Opus (`claude-opus`); the batches, #11488's
  card and this finish on Sonnet (`claude-sonnet`). Per PR:

  | PR | Unit | Cache read | Turns | Wall clock |
  | --- | --- | --- | --- | --- |
  | #11473 | census #11467 | 32.4M | 442 | 33 min |
  | #11487 | batch #11468 | 16.6M | 117 | ~33 min |
  | #11490 | batch #11469 | 15.4M | 116 | ~50 min |
  | #11486 | batch #11470 | 5.0M | 49 | ~27 min |
  | #11489 | batch #11471 | 23.4M | 147 | ~44 min |
  | #11495 | #11488 | 5.2M | 57 | 17 min |

- Cost: summed over the 6 unit PRs, 98.0M cache read and 928 turns, as each
  tracker entry wrote it. The finish unit's is on its own PR. Wall clock for
  the run: not recorded. Weekly quota: not recorded.
- Owner review: none. No `docs/decisions.md` entry or wire-format change.
