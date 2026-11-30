# Rivals of Ixalan census

The Rivals of Ixalan (RIX) cards not yet in the pool, and which wait on a
capability. Derived 2026-11-30 from MTGJSON's set list (AllPrintings of
2026-11-24) against `data/cards/` at 595fb3714 (census #10561, tracker
#10560). The set list is `data/decks/sets/rix/all.txt`, which the suite
reads, so every card of the set stays in the pool.

RIX has 205 whole card names from 212 printings, 198 `normal` and 14
`transform` (7 transforming double-faced cards, a printing per face); the set
list holds the 205. The census counted 150 missing, all 7 double-faced cards
among them.

| Place | Cards |
| --- | --- |
| Translated (census PR) | 34 |
| Batches #10569 through #10574 | 112 |
| Capability issues #10565 through #10568 | 4 (4 issues) |

- Trend: the first dry run translated 34 of the 150 missing; 4 cards (4
  issues) needed a capability: #10565 Blood Sun, #10566 Tetzimoc, Primal
  Death, #10567 Blazing Hope, then #10568 Timestream Navigator, hardest
  first.
- No shape-first batch 1: ascend and the city's blessing (Skymarcher
  Aspirant, Secrets of the Golden City), enrage (Ripjaw Raptor), explore
  (Wildgrowth Walker), raid (Goblin Boarders) and Treasure (The Golden City
  of Orazca) were written, and the census added the set's shared tokens
  (hexproof Merfolk, trampling Dinosaur, lifelink Vampire). The six batches
  were name runs of 18 or 19, none blocked.

## Decks

None is committed: decks are optional, so `data/decks/sets/rix/` holds only
the set list, 205 names.

## How it went

Finished 2026-11-30.

| Route | Cards | PRs |
| --- | --- | --- |
| Translated (census) | 34 | #10575 |
| Batches | 111 | #10589 (19), #10585 (19), #10590 (18), #10588 (19), #10577 (18), #10586 (18) |
| Behind a capability | 5 | below |

- Census trend: the first dry run translated 34 of the 150 missing; 4
  needed a capability. Batches overturned one verdict: batch 3 sent Journey
  to Eternity // Atzal, Cave of Eternity to its own issue (#10587).
- Capability issues, hardest first: #10565 Blood Sun (#10582, then fix
  #10593 as #10595), #10566 Tetzimoc, Primal Death (#10580), #10567 Blazing
  Hope (#10581, then fix #10591 as #10594), #10568 Timestream Navigator
  (#10579); then the batch-filed #10587 Journey to Eternity (#10592, then
  fixes #10599 as #10601 and #10604 as #10607, and #10608).
- Filed along the way: #10587 (batch verdict, above); #10591, #10593 and
  #10599 (audit findings, below); #10604 (a card entering transformed judged
  on its front face, filed by #10599's unit); #10606 (the same symptom,
  closed as a duplicate of #10604); #10600 (a token host's Aura not finding
  its graveyard card: #10604's symptom, closed as not planned, its check
  merged as #10608, which closes no issue). Neither #10606 nor #10600 counts
  as a capability. The `claude` label fired twice on the census (#10561), on
  #10587 and on #10599; each time the second session stood down.
- Process, the owner's rules for this run: batches cut shape-first,
  carrying the remainder and grep sentences; capabilities labelled as
  filed, once at template and the pool grepped for a card already writing
  the clause; a cap of 10 in flight, audit subagents included; watch for a
  capability renaming a wire shape an in-flight batch uses. Every batch but
  batch 3 finished whole.
- Audits: 5 of 5 capability PRs, plus fix #10607, by subagent; one found a
  rules defect and two a test gap. Reviewed inline: #10589, #10590, #10594,
  #10595, #10601 and #10608; #10577, #10585, #10586 and #10588 were card
  data and scenarios only. Skipped the census (#10575, card data and
  scenarios). Each is recorded on #10560.
  - #10592 (Journey to Eternity): a merged host split by CR 731.3e was only
    partly returned, and the host's new object became a referent for every
    `Attached` dies trigger. Fix #10599, merged as #10601.
  - #10581 (Blazing Hope): no rules defect; both scenarios cast on the
    caster's own turn, so an active-player reading stayed green. Fix
    #10591, merged as #10594.
  - #10582 (Blood Sun): no rules defect; no scenario put a land with a
    static or player ability under Blood Sun, and a comment was garbled.
    Fix #10593, merged as #10595.
  - #10579, #10580 and #10607: clean.
- Renderer wording was deferred for the cards `data/oracle-unrendered/`
  marks, 107 of the set's 205 names.
- Models: batches on Sonnet (`claude-sonnet`); the census, every
  capability, every fix and the finish on Opus (`claude`). Effort was not
  recorded. Per batch PR:

  | PR | Batch | Model | Cards | Cache read | Turns | Wall clock |
  | --- | --- | --- | --- | --- | --- | --- |
  | #10589 | 1 (#10569) | Sonnet | 19 of 19 | 22.9M | 147 | ~40 min |
  | #10585 | 2 (#10570) | Sonnet | 19 of 19 | 20.3M | 142 | ~31 min |
  | #10590 | 3 (#10571) | Sonnet | 18 of 19 | 34.6M | 187 | ~48 min |
  | #10588 | 4 (#10572) | Sonnet | 19 of 19 | 23.8M | 154 | ~35 min |
  | #10577 | 5 (#10573) | Sonnet | 18 of 18 | 8.7M | 83 | ~15 min |
  | #10586 | 6 (#10574) | Sonnet | 18 of 18 | 19.5M | 129 | ~35 min |

- Cost: 260.0M cache read, 3.22M cache write and 1162k output over all 17
  unit PRs' recorded sessions; 2088 turns over the 16 that recorded them
  (#10594 did not); 366 session-minutes in all. The finish unit's is on its
  own PR. Wall clock ~4.4h, from the tracker's opening (2026-11-30 19:01
  UTC) to the last unit's merge (#10608, 2026-11-30 23:25 UTC), then the
  finish. Weekly quota: not recorded.
- `data/legalities.json`: regenerated by the finish's `parun ingest`, from
  MTGJSON AtomicCards of 2026-11-30. It gained 151 rows, the 150 RIX names
  the census counted and Assembly-Worker (added off the tracker by #10576),
  and lost or changed none; every RIX name now has one. It restamped no
  card's Oracle text.
- Owner review:
  - No merged unit added a `docs/decisions.md` or
    `docs/synthetic-readings.md` entry.
  - Wire-format changes: #10579 `CostComponent.ExileThis` folded into
    `MoveThisFrom {zone: Battlefield}`, 31 cards rewritten; #10581
    `Operand.YourCounters` renamed `Operand.Yours`, taking a
    `PlayerMeasure`; #10582 `Modification.LoseAllAbilities` gains an
    optional payload. Additions: #10580 `CostComponent.RevealThis`; #10592
    the reserved slot `thatDepartedCard`.
