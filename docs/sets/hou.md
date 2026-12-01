# Hour of Devastation census

The Hour of Devastation (HOU) cards not yet in the pool, and which wait on a
capability. Derived 2026-12-01 from MTGJSON's set list (AllPrintings of
2026-12-01) against `data/cards/` at 1ff51fe01 (census #10634, tracker
#10633). The set list is `data/decks/sets/hou/all.txt`, which the suite
reads, so every card of the set stays in the pool.

HOU has 199 whole card names from 219 printings, 199 `normal` (the five
basic lands three times each) and 20 `aftermath` (10 aftermath split cards,
a printing per half); the set list holds the 199. The census counted 153
missing, 9 of the 10 aftermath cards among them.

| Place | Cards |
| --- | --- |
| Translated (census PR) | 33 |
| Batches #10635 through #10640 | 118 |
| Capability issues #10641, #10642 | 2 (2 issues) |

- Trend: the first dry run translated 33 of the 153 missing; 2 cards (2
  issues) needed a capability: #10641 Abandoned Sarcophagus, #10642
  Imminent Doom.
- Batch 1 (#10635, 20 cards) held every card of five shapes no pool card
  wrote: the Desert-or-Desert-card-in-graveyard condition (8 cards), lands
  you control not untapping during your next untap step (5), "whenever you
  exert a creature" (2), eternalize with a discard in its cost (2), and a
  God's own dies-return to hand (3). The five name runs (#10636 through
  #10640, of 20, 20, 20, 19 and 19 cards) used none of them, so none was
  blocked.
- Translate rejected plain cycling (11 cards) and planeswalker loyalty (4),
  both of which the pool writes. Afflict, eternalize, exert, Deserts, -1/-1
  counters and aftermath were written; the single-card tokens (Crested
  Sunmare's Horse, The Locust God's Insect, Rhonas's Last Stand's Snake)
  stayed in their runs.

## Decks

None is committed: decks are optional, so `data/decks/sets/hou/` holds only
the set list, 199 names.

## How it went

Finished 2026-12-01.

| Route | Cards | PRs |
| --- | --- | --- |
| Translated (census) | 33 | #10643 |
| Batches | 117 | #10648 (20), #10647 (20), #10649 (19), #10651 (20), #10646 (19), #10652 (19) |
| Behind a capability | 3 | below |

- Census trend: the first dry run translated 33 of the 153 missing; 2
  needed a capability. One batch overturned a verdict: batch 3 (#10637)
  found Fraying Sanity's mill count needs the enchanted player framed in a
  `Mill` quantity, and filed it as capability #10645.
- Capability issues, hardest first: #10641 Abandoned Sarcophagus (#10644),
  #10642 Imminent Doom (#10650), #10645 Fraying Sanity (#10653).
- Filed along the way: #10645 (Fraying Sanity's framed mill count), #10667
  (Visage of Bolas's search scenario never found the real Nicol Bolas, the
  Deceiver; fixed by #10669, which also removed a double shuffle in the
  card data).
- Process, the owner's rules for this run: batches cut shape-first,
  carrying the remainder and grep sentences; capabilities labelled as
  filed, once at template and the pool grepped for a card already writing
  the clause; a cap of 10 in flight, audit subagents included; watch for a
  capability renaming a wire shape an in-flight batch uses (#10644 renamed
  `whenDiscarded`'s spelling, which no batch card wrote).
- Audits: 2 of 3 capability PRs, by subagent; neither found a rules defect.
  Reviewed inline: #10648 and #10652, which added position-lint
  author-table rows, and #10653, which reclassified the `Mill` quantity's
  position and added an author row. #10646, #10647, #10649, #10651 and
  #10669 were card data and scenarios only. Skipped the census (#10643,
  card data and scenarios). Each is recorded on #10633.
  - #10644 (Abandoned Sarcophagus): clean. `Replacement.admitsDiscard` is
    `whenDiscarded`'s one reader, and the old cases answer as before; the
    discard cause rides on the proposed move, so "wasn't cycled" is about
    that move only.
  - #10650 (Imminent Doom): clean. With `fixed` empty, `asTriggered` keeps
    the same triggers in the same order with the same bindings in every
    gatherer, and a copied trigger keeps the fixed binding.
- Renderer wording was deferred for the cards `data/oracle-unrendered/`
  marks, 100 of the set's 199 names.
- Models: batches on Sonnet (`claude-sonnet`); the census, the
  capabilities, the fix and the finish on Opus (`claude`). Effort was not
  recorded. Per batch PR:

  | PR | Batch | Model | Cards | Cache read | Turns | Wall clock |
  | --- | --- | --- | --- | --- | --- | --- |
  | #10648 | 1 (#10635) | Sonnet | 20 of 20 | 17.6M | 122 | ~30 min |
  | #10647 | 2 (#10636) | Sonnet | 20 of 20 | 19.0M | 142 | ~29 min |
  | #10649 | 3 (#10637) | Sonnet | 19 of 20 | 31.7M | 196 | ~36 min |
  | #10651 | 4 (#10638) | Sonnet | 20 of 20 | 16.7M | 128 | ~37 min |
  | #10646 | 5 (#10639) | Sonnet | 19 of 19 | 20.7M | 137 | ~29 min |
  | #10652 | 6 (#10640) | Sonnet | 19 of 19 | 41.7M | 252 | ~58 min |

- Cost: 249.0M cache read, 2.86M cache write and 1083k output over all 11
  unit PRs' recorded sessions (the census's including its 8 subagents);
  2003 turns; ~351 session-minutes in all. The finish unit's is on its own
  PR. Wall clock ~3.4h, from the tracker's opening (2026-12-01 08:54 UTC)
  to the last unit's merge (#10669, 2026-12-01 12:19 UTC), then the
  finish. Weekly quota: not recorded.
- `data/legalities.json`: regenerated by the finish's `parun ingest`, from
  MTGJSON AtomicCards of 2026-11-30. It gained 153 rows, the 153 HOU names
  the census counted, and lost or changed none; every HOU name now has one.
  It restamped no card's Oracle text.
- Owner review:
  - No merged unit added a `docs/decisions.md` or
    `docs/synthetic-readings.md` entry.
  - Wire-format changes: #10644 `ZoneChangePattern.whenDiscarded` is now a
    `DiscardMatch` (`Only` or `Except` a cause); Library of Leng's
    `"ByEffect"` became `{"type":"Only","value":"ByEffect"}`, its only
    writer. Additions: #10644 `DiscardMatch`; #10650
    `TriggeredAbility.fixed`.
