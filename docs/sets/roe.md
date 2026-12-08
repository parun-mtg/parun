# Rise of the Eldrazi census

The Rise of the Eldrazi (ROE) cards not yet in the pool, and which wait on a
capability. Derived 2026-12-08 from MTGJSON's set list (AllPrintings
5.3.0+20261206) against `data/cards/` at 845ceb22 (census #11517, tracker
#11516). The set list is `data/decks/sets/roe/all.txt`, which the suite
reads, so every card of the set stays in the pool.

ROE has 233 whole card names, all `normal` or `leveler`. 60 were in the pool;
the census counted 173 missing.

| Place | Cards |
| --- | --- |
| Translated (census PR) | 46 |
| Batch 1 #11521 | 16 |
| Name runs #11522 through #11527 | 107 |
| Capability issues #11519, #11520 | 4 (2 issues) |

- Trend: the first dry run translated 46 of the 173 missing; 4 cards (2
  issues) needed a capability. 24 of ROE's cards are level up, which translate
  skips without a rejection; 23 of them were in the name runs.
- Batch 1 (#11521, 16 cards) held the Eldrazi Spawn token and level-counter
  filter shapes; #11519 was also blocked by it.
- No keyword-only card was missing.

## Decks

None is committed: decks are optional, so `data/decks/sets/roe/` holds only
the set list, 233 names.

## How it went

Finished 2026-12-08.

| Route | Cards | PRs |
| --- | --- | --- |
| Translated (census) | 46 | #11529 |
| Batches | 123 | #11530 (16), #11535 (18), #11537 (18), #11539 (18), #11531 (18), #11538 (18), #11532 (17) |
| Behind a capability | 4, plus 0 from other sets | below |

- Census trend: the first dry run translated 46 of the 173 missing; 4
  needed a capability.
- Capability issues, hardest first: #11519 Spawnsire of Ulamog (#11540),
  #11520 Kozilek, Butcher of Truth; Emrakul, the Aeons Torn; Ulamog, the
  Infinite Gyre (#11536; no engine change was needed).
- Filed along the way: #11543 (Spawnsire casts one card of a multi-card
  outside entry).
- Audits: 1 of 2 capability PRs (#11540); 1 found a rules defect. #11536
  changed no engine files and was not audited.
  - #11540: `holdFound` stood in a multi-card outside entry as one object;
    fixed by #11543 (PR #11544).
- Deferred: Eldrazi Temple's `activations` half has no scenario (#11537);
  16 unrendered `data/oracle-unrendered/` markers (#11537); Renegade
  Doppelganger's controller-filter observer (#11538). Not recorded for the
  other units.
- Models: census and capabilities `claude-opus`; batches and this finish
  `claude-sonnet`. Per PR (cache read, turns, wall clock; Scars of Mirrodin
  ran concurrently):

  | PR | Unit | Cache read | Turns | Wall clock |
  | --- | --- | --- | --- | --- |
  | #11529 | census #11517 | 71.2M | 673 | 38 min |
  | #11530 | batch 1 #11521 | 7.7M | 74 | ~15 min |
  | #11531 | run #11525 | 7.2M | not recorded | 18 min |
  | #11532 | run #11527 | 12.2M | 100 | 19 min |
  | #11535 | run #11522 | 12.7M | 107 | ~27 min |
  | #11536 | capability #11520 | 13.5M | 107 | 27 min |
  | #11537 | run #11523 | 18.6M | 138 | ~28 min |
  | #11538 | run #11526 | 21.4M | 146 | ~35 min |
  | #11539 | run #11524 | 12.2M | 94 | 36 min |
  | #11540 | capability #11519 | 17.5M | 111 | 20 min |
  | #11544 | fix #11543 | 5.5M | 54 | 12 min |

- Cost: summed over the 11 unit PRs, 199.7M cache read and 1604 turns (#11531's
  not recorded), as each PR's `Cost:` line wrote it, except that #11529's and
  #11544's figures come from the tracker's run record. The finish unit's is on
  its own PR. Wall clock for the run: not recorded. Weekly quota: not
  recorded.
- Owner review: none. No `docs/decisions.md` entry or wire-format change was
  recorded in the unit PRs.
