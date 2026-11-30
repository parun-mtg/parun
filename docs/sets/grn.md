# Guilds of Ravnica census

The Guilds of Ravnica (GRN) cards not yet in the pool, and which wait on a
capability. Derived 2026-11-30 from MTGJSON's set list (AllPrintings of
2026-11-29) against `data/cards/` at 54dd029dc (census #10463, tracker
#10462). The set list is `data/decks/sets/grn/all.txt`, which the suite
reads, so every card of the set stays in the pool.

GRN has 268 whole card names from 273 printings, 263 `normal` and 10 `split`;
the set list holds the 268. The census counted 195 missing, 10 of them split
cards.

| Place | Cards |
| --- | --- |
| Translated (census PR) | 57 |
| Batches #10469 through #10475 | 134 |
| Capability issues #10465 through #10468 | 4 (4 issues) |

- Trend: the first dry run translated 57 of the 195 missing; 4 cards (4
  issues) needed a capability: #10465 Beamsplitter Mage, #10466 Selective
  Snare, #10467 Guildmages' Forum, then #10468 Whispering Snitch, hardest
  first.
- No GRN card's whole text is keywords. The translator was not widened: its
  rejections spread over many nodes, the largest surveil (15), a construct
  the pool already writes.
- No shape-first batch 1: undergrowth's count is written by Vigorspore Wurm
  (a GRN card already in the pool) and "whenever you surveil" by Matoya,
  Archon Elder; jump-start, mentor and convoke by pool cards too. The seven
  batches were name runs of 19 or 20, none blocked.
- RNA overlap: RNA's last open capability, #10433 (War Tax, attack costs),
  was in flight; no GRN capability edited `Parun.Engine.AttackCost`.

## Decks

None is committed: decks are optional, so `data/decks/sets/grn/` holds only
the set list, 268 names.

## How it went

Finished 2026-11-30.

| Route | Cards | PRs |
| --- | --- | --- |
| Translated (census) | 57 | #10477 |
| Batches | 133 | #10483 (19), #10484 (19), #10489 (19), #10485 (19), #10486 (19), #10488 (19), #10495 (19) |
| Behind a capability | 5 | below |

- Census trend: the first dry run translated 57 of the 195 missing; 4
  needed a capability. Batches overturned one verdict: batch 1 sent Chamber
  Sentry to its own issue (#10482).
- Capability issues, hardest first: #10465 Beamsplitter Mage (#10481, then
  fix #10500 as #10512), #10466 Selective Snare (#10479), #10467
  Guildmages' Forum (#10480), #10468 Whispering Snitch (#10478); then the
  batch-filed #10482 Chamber Sentry (#10490).
- Filed along the way: #10482 (batch verdict, above); #10487 (an optional
  asked of a target slot reading `thoseWhoMay` declined unasked, Risk
  Factor; filed by batch 6, merged as #10496); #10491, #10492, #10497 and
  #10500 (audit fixes, below); #10476 (translate bound Ornery Goblin's "that
  creature" to the attacker only; filed by the census, merged as #10498,
  left off the tracker).
- Process, the owner's rules for this run: batches cut shape-first, carrying
  the remainder and grep sentences; capabilities labelled as filed, once at
  template and the pool grepped for a card already writing the clause; a cap
  of 10 in flight, audit subagents included. Every batch but batch 1
  finished whole.
- Audits: 4 of 5 capability PRs, plus fixes #10496 and #10512, by subagent;
  one found rules defects. Reviewed inline: #10483, #10484, #10485, #10486,
  #10488, #10489, #10490, #10493, #10494, #10495 and #10499. Skipped the
  census (#10477, card data and scenarios). Each is recorded on #10462.
  - #10481 (Beamsplitter Mage, audited before merge): the copy's candidates
    were judged from the copier where the condition judges from the spell's
    controller; a copy that could not target its chosen creature was still
    created (predating #10481, shared by Ivy, Gleeful Spellthief, Zevlor,
    Elturel Exile and Frontline Heroism); no scenario proved "you control".
    Fix #10500, merged as #10512.
  - #10479 (Selective Snare): no rules defect; no scenario told which
    creature type was recorded, and the two-slot lint counted per mode. Fix
    #10491, merged as #10494.
  - #10480 (Guildmages' Forum): no rules defect; nothing proved the rider's
    creature half. Fix #10492, merged as #10493.
  - #10496 (Risk Factor's fix): no rules defect; two-player scenarios could
    not tell "target opponent" from "each opponent". Fix #10497, merged as
    #10499.
  - #10478 (Whispering Snitch): clean.
  - #10512 (Beamsplitter's fix): clean; one stale `copyRetargets` comment,
    fixed by this finish.
- Scenarios the units deferred: not recorded. Renderer wording was deferred
  for the cards `data/oracle-unrendered/` marks, 138 of the set's 268 names.
- Models: batches on Sonnet (`claude-sonnet`); the census, every
  capability, every fix and the finish on Opus (`claude`). Effort was not
  recorded. Per batch PR:

  | PR | Batch | Model | Cards | Cache read | Turns | Wall clock |
  | --- | --- | --- | --- | --- | --- | --- |
  | #10483 | 1 (#10469) | Sonnet | 19 of 20 | 16.9M | 118 | 29 min |
  | #10484 | 2 (#10470) | Sonnet | 19 of 19 | 14.6M | 115 | 30 min |
  | #10489 | 3 (#10471) | Sonnet | 19 of 19 | 25.6M | 166 | 38 min |
  | #10485 | 4 (#10472) | Sonnet | 19 of 19 | 14.9M | 103 | 31 min |
  | #10486 | 5 (#10473) | Sonnet | 19 of 19 | 27.5M | 182 | 34 min |
  | #10488 | 6 (#10474) | Sonnet | 19 of 19 | 20.2M | 133 | 37 min |
  | #10495 | 7 (#10475) | Sonnet | 19 of 19 | 27.5M | 176 | 35 min |

- Cost: 278.7M cache read, 3.50M cache write, 1213k output and 2277 turns
  over all 18 unit PRs' recorded sessions; 436 session-minutes in all. The
  finish unit's is on its own PR. Wall clock ~5.1h, from the tracker's
  opening (2026-11-30 08:00 UTC) to the last unit's merge (#10512,
  2026-11-30 13:05 UTC), then the finish. Weekly quota: not recorded.
- `data/legalities.json`: regenerated by the finish's `parun ingest`, from
  MTGJSON of 2026-11-29. It gained 240 rows, 195 GRN names and 45 others
  (the 44 Dominaria census cards of #10513, and War Tax of #10464), and
  lost or changed none; every GRN name now has one. It restamped no card's
  `oracleText`.
- Owner review: no `docs/decisions.md` or `docs/synthetic-readings.md`
  entry was added. Wire-format changes:
  - #10478: `PlayerActsTrigger` gains a frequency (first time each turn).
  - #10479: `Together.OfChosenSubtype`.
  - #10480: `ManaRiderEffect` gains a counter rider.
  - #10481: `Filter.CouldBeTargetedBy`.
