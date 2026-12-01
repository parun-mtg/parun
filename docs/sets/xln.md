# Ixalan census

The Ixalan (XLN) cards not yet in the pool, and which wait on a capability.
Derived 2026-12-01 from MTGJSON's set list (AllPrintings of 2026-11-30)
against `data/cards/` at 1c309a7d1 (census #10613, tracker #10612). The set
list is `data/decks/sets/xln/all.txt`, which the suite reads, so every card
of the set stays in the pool.

XLN has 274 whole card names from 299 printings, 279 `normal` and 20
`transform` (10 transforming double-faced cards, a printing per face); the
set list holds the 274. The census counted 196 missing, 8 of the 10
double-faced cards among them.

| Place | Cards |
| --- | --- |
| Translated (census PR) | 67 |
| Batches #10615 through #10621 | 128 |
| Capability issue #10614 | 1 (1 issue) |

- Trend: the first dry run translated 67 of the 196 missing; 1 card (1
  issue) needed a capability: #10614 Admiral Beckett Brass.
- No shape-first batch 1: explore (Cenote Scout, Wildgrowth Walker), raid
  (Goblin Boarders), enrage (Ripjaw Raptor), Treasure (The Golden City of
  Orazca) and crew were written, and the census added the 2/2 menacing
  Pirate token (Fathom Fleet Captain) and reused the lifelink Vampire,
  trampling Dinosaur and hexproof Merfolk tokens. Three shapes the pool
  lacked each had one XLN card: Dowsing Dagger's 0/2 defender Plant token,
  Jace, Cunning Castaway's 2/2 Illusion token, and Repeating Barrage's raid
  activation restriction. The seven batches were name runs of 18 or 19,
  none blocked.

## Decks

None is committed: decks are optional, so `data/decks/sets/xln/` holds only
the set list, 274 names.

## How it went

Finished 2026-12-01.

| Route | Cards | PRs |
| --- | --- | --- |
| Translated (census) | 67 | #10622 |
| Batches | 128 | #10629 (19), #10630 (19), #10628 (18), #10627 (18), #10623 (18), #10625 (18), #10624 (18) |
| Behind a capability | 1 | below |

- Census trend: the first dry run translated 67 of the 196 missing; 1
  needed a capability. No batch overturned a verdict: every batch finished
  whole.
- Capability issues, hardest first: #10614 Admiral Beckett Brass (#10626).
- Filed along the way: none.
- Process, the owner's rules for this run: batches cut shape-first,
  carrying the remainder and grep sentences; capabilities labelled as
  filed, once at template and the pool grepped for a card already writing
  the clause; a cap of 10 in flight, audit subagents included; watch for a
  capability renaming a wire shape an in-flight batch uses (no batch body
  wrote the filter #10626 changed).
- Audits: 1 of 1 capability PRs, by subagent; it found no rules defect.
  Reviewed inline: #10628 and #10629, each adding a position-lint
  author-table row. #10623, #10624, #10625, #10627 and #10630 were card
  data and scenarios only. Skipped the census (#10622, card data and
  scenarios). Each is recorded on #10612.
  - #10626 (Admiral Beckett Brass): clean. The other
    `DealtDamageThisTurn` writers read as before, and every target path
    builds its filter context through `SourceContext.framedWith`.
- Renderer wording was deferred for the cards `data/oracle-unrendered/`
  marks, 141 of the set's 274 names.
- Models: batches on Sonnet (`claude-sonnet`); the census, the capability
  and the finish on Opus (`claude`). Effort was not recorded. Per batch PR:

  | PR | Batch | Model | Cards | Cache read | Turns | Wall clock |
  | --- | --- | --- | --- | --- | --- | --- |
  | #10629 | 1 (#10615) | Sonnet | 19 of 19 | 21.5M | 146 | ~28 min |
  | #10630 | 2 (#10616) | Sonnet | 19 of 19 | 13.2M | 103 | ~36 min |
  | #10628 | 3 (#10617) | Sonnet | 18 of 18 | 11.2M | 88 | ~28 min |
  | #10627 | 4 (#10618) | Sonnet | 18 of 18 | 8.8M | 76 | ~26 min |
  | #10623 | 5 (#10619) | Sonnet | 18 of 18 | 13.6M | 103 | ~21 min |
  | #10625 | 6 (#10620) | Sonnet | 18 of 18 | 9.7M | 83 | ~22 min |
  | #10624 | 7 (#10621) | Sonnet | 18 of 18 | 16.3M | 124 | ~21 min |

- Cost: 151.8M cache read, 2.19M cache write and 831k output over all 9
  unit PRs' recorded sessions; 1313 turns; 242 session-minutes in all. The
  finish unit's is on its own PR. Wall clock ~2.2h, from the tracker's
  opening (2026-12-01 01:41 UTC) to the last unit's merge (#10629,
  2026-12-01 03:51 UTC), then the finish. Weekly quota: not recorded.
- `data/legalities.json`: LEGALITIES
- Owner review:
  - No merged unit added a `docs/decisions.md` or
    `docs/synthetic-readings.md` entry.
  - Wire-format changes: #10626 `Filter.DealtDamageThisTurn` gains
    `sourcesAtLeast` (wire default 1, the old form kept). Additions: #10626
    `Filter.HeldByMatching`.
