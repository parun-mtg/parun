# Scars of Mirrodin census

The Scars of Mirrodin (SOM) cards not yet in the pool, and which wait on a
capability. Derived 2026-12-08 from MTGJSON's set list (AllPrintings
5.3.0+20261206) against `data/cards/` at 8ce76c5b (census #11501, tracker
#11500). The set list is `data/decks/sets/som/all.txt`, which the suite
reads, so every card of the set stays in the pool.

SOM has 234 whole card names, all `normal`. 66 were in the pool; the census
counted 168 missing.

| Place | Cards |
| --- | --- |
| Translated (census PR) | 71 |
| Name runs #11502 through #11506 | 97 |
| Capability issues | 0 |

- Trend: the first dry run translated 70 of the 168 missing (Tel-Jilad
  Fallen, keyword-only, was hand-written); none needed a capability.
- No batch 1: no shape new to the pool was needed by two SOM cards, so no
  name run was blocked.

## Decks

None is committed: decks are optional, so `data/decks/sets/som/` holds only
the set list, 234 names.

## How it went

Finished 2026-12-08.

| Route | Cards | PRs |
| --- | --- | --- |
| Translated (census) | 71 | #11507 |
| Batches | 97 | #11511 (20), #11512 (20), #11510 (19), #11509 (19), #11508 (19) |
| Behind a capability | 0 | below |

- Census trend: the first dry run translated 70 of the 168 missing; 0
  needed a capability.
- Capability issues: none.
- Filed along the way: none.
- Audits: 0 of 0 capability PRs. No audit ran: every unit was card data and
  scenarios, plus one additive `Oracle.Target` renderer arm (#11511), one
  `CardSpec` list line (#11508, #11512) and one `FilterPositionLintSpec` row
  (#11509, #11510, #11512). Each was reviewed inline and is recorded on #11500.
- Deferred: unrendered `data/oracle-unrendered/` markers, 19 in #11510, 14 in
  #11509 and 17 in #11512; #11510's Liege of the Tangle per-land expiry has
  no scenario (no pool card removes an awakening counter). Not recorded for
  the other batches.
- Models: all units on `claude-opus` (census) or `claude-sonnet` (batches and
  this finish). Per PR:

  | PR | Unit | Cache read | Turns | Wall clock |
  | --- | --- | --- | --- | --- |
  | #11507 | census #11501 | 48.0M | 570 | 35 min |
  | #11508 | batch #11506 | 9.7M | 82 | ~20 min |
  | #11509 | batch #11505 | 19.8M | 129 | ~36 min |
  | #11510 | batch #11504 | 21.3M | 151 | ~40 min |
  | #11511 | batch #11502 | 25.6M | 151 | 41 min |
  | #11512 | batch #11503 | 20.7M | 135 | ~57 min |

- Cost: summed over the 6 unit PRs, 145.1M cache read and 1218 turns, as each
  PR's `Cost:` line wrote it. The finish unit's is on its own PR. Wall clock
  for the run: not recorded. Weekly quota: not recorded.
- Owner review: none. No `docs/decisions.md` entry or wire-format change.
