# Ikoria: Lair of Behemoths census

The Ikoria: Lair of Behemoths (IKO) cards not yet in the pool, and which wait
on a capability. Derived 2026-11-28 from MTGJSON's set list (AllPrintings of
2026-11-24) against `data/cards/` at 58c61aed (census #10255, tracker
#10254). The set list is `data/decks/sets/iko/all.txt`, which the suite
reads, so every card of the set stays in the pool.

IKO has 265 whole card names from 320 `normal` and 69 `mutate` printings;
the set list holds the 265. The census counted 205 missing (29 mutate
cards).

| Place | Cards |
| --- | --- |
| Translated (census PR) | 23 |
| Batches #10264 through #10271 | 164 (24 mutate cards, 3 planeswalkers, 5 companions) |
| Capability issues #10256 through #10263 | 18 (8 issues) |

- Trend: the first dry run translated 23 of the 205 missing; 18 cards (8
  issues) needed a capability.
- No IKO card's whole text is keywords. Translate skips every
  `mutate`-layout card and stops at planeswalker loyalty fields, so those
  were hand-written; mutate, cycling, keyword counters and companion were
  all in the pool already.
- Shapes no pool card wrote, first written by one batch and reused by later
  ones: the Mentor wording (#10265 first; #10266, #10267 and #10271 blocked
  by it) and "a card with a cycling ability" (#10269 first; #10271 blocked by
  it). The five Mythos' mana-spent condition on a spell sat in one batch
  (#10268).
- No two capability issues shared an edit site, so the census added no
  blocked-by links among them.

## Decks

None is committed: decks are optional, so `data/decks/sets/iko/` holds only
the set list, 265 names.

## How it went

Finished 2026-11-29.

| Route | Cards | PRs |
| --- | --- | --- |
| Translated (census) | 23 | #10272 |
| Batches | 160 | #10276 (21), #10275 (21), #10283 (21), #10286 (20), #10274 (13), #10282 (6), #10280 (19), #10279 (19), #10284 (20) |
| Behind a capability | 22 | below |

- Census trend: the first dry run translated 23 of the 205 missing; 18
  needed a capability. Batches overturned five verdicts: batch 5's remainder
  sent Memory Leak to #10281, batch 4 Lavabrink Venturer to #10285, batch 6
  Quartzwood Crasher to #10277 and batch 7 Swallow Whole to #10278; capability
  #10260 (Crystalline Giant) needed none (#10297).
- Batch remainders: batch 2 (#10265) stopped after 9 of 21 on Sonnet and was
  rewritten for the 12 left, finished on Opus in the same draft (#10275);
  batch 5 (#10268) stopped at 13 of 20, its unit filing remainder #10273,
  finished on Opus (#10282).
- Capability issues, hardest first: #10256 Zilortha, Strength Incarnate
  (#10288), #10257 Unpredictable Cyclone (#10291), #10281 Memory Leak
  (#10287), #10278 Swallow Whole (#10289), #10285 Lavabrink Venturer
  (#10290), #10262 Valiant Rescuer and Rielle, the Everwise (#10292), #10258
  Yidaro, Wandering Monster (#10294), #10277 Quartzwood Crasher (#10293),
  #10261 Boot Nipper, Ferocious Tigorilla, Flycatcher Giraffid, Helica
  Glider, Wingfold Pteron and Grimdancer (#10295), #10260 Crystalline Giant
  (#10297), #10263 Eerie Ultimatum (#10299), #10259 Archipelagore,
  Auspicious Starrix, Huntmaster Liger, Insatiable Hemophage and Porcuparrot
  (#10300). The orchestrator serialized #10263 after #10281 and #10259 after
  #10258, which shared an edit site.
- Filed along the way: #10273 (batch 5's remainder), #10277, #10278, #10281,
  #10285 (batch verdicts, above), #10296 (an audit fix, below).
- Fix issues: #10296 a draw another replacement substitutes (Plagiarize,
  Alhammarret's Archive) kept the cycling cause, so Unpredictable Cyclone
  applied to it (#10298). It got one fix round and no audit of its own.
- Audits: 5 of 12 capability PRs, by subagent; 1 found a rules defect.
  Reviewed inline: #10275, #10279, #10282, #10283, #10286, #10287, #10290,
  #10292, #10293, #10295 and #10299. Skipped the census, four batches,
  #10297 and #10298 (card data, scenarios or one fix round). Each is
  recorded on #10254.
  - #10291: a substituted draw kept the cycling cause, filed #10296.
  - #10288, #10289, #10294: clean.
  - #10300: no rules defect; `Parun.Engine.Interchangeable`'s inventory of
    `History.pastTurns` readers lacked the mutate count, folded into the
    finish with #10294's game-long discard tally, also missing.
- Models: batches on Sonnet at medium effort (`claude-sonnet`); the census,
  both remainders, every capability and fix, and the finish on Opus
  (`claude`), whose effort was not recorded. Per batch PR:

  | PR | Batch | Model | Cards | Cache read | Turns | Wall clock |
  | --- | --- | --- | --- | --- | --- | --- |
  | #10276 | 1 (#10264) | Sonnet | 21 of 21 | 14.1M | 110 | 22 min |
  | #10275 | 2 (#10265) | Sonnet, then Opus | 9, then 12, of 21 | 8.9M, then 13.2M | 82, then 109 | 20, then 33 min |
  | #10283 | 3 (#10266) | Sonnet | 21 of 21 | 19.0M | 142 | 21 min |
  | #10286 | 4 (#10267) | Sonnet | 20 of 21 | 52.5M | 273 | 46 min |
  | #10274 | 5 (#10268) | Sonnet | 13 of 20 | 12.6M | 108 | 15 min |
  | #10282 | 5, remainder (#10273) | Opus | 6 of 7 | 19.2M | 145 | 21 min |
  | #10280 | 6 (#10269) | Sonnet | 19 of 20 | 21.3M | 163 | 35 min |
  | #10279 | 7 (#10270) | Sonnet | 19 of 20 | 19.0M | 145 | 33 min |
  | #10284 | 8 (#10271) | Sonnet | 20 of 20 | 28.5M | 188 | 36 min |

- Cost: 382.8M cache read, 4.17M cache write, 1418k output and 2956 turns
  over all 23 unit PRs (24 sessions, #10275 having two); 574
  session-minutes in all. A second session the #10296 label fired stopped on
  finding #10298 open; its cost was not recorded. The finish unit's is on
  its own PR. Wall clock ~6.9h, from the tracker's opening (2026-11-28 22:46
  UTC) to the last unit's merge (#10300, 2026-11-29 05:41 UTC), then the
  finish.
- `data/legalities.json`: regenerated by the finish's `parun ingest`, from
  MTGJSON of 2026-11-24. It gained 205 rows, the 205 IKO names the census
  counted missing, and lost none; every IKO name now has one. It wrote no
  card. It restamped one `oracleText`, Valki, God of Lies // Tibalt, Cosmic
  Impostor's bracketed loyalty costs, which do not match Scryfall and were
  reverted.
- Owner review:
  - `docs/decisions/`: #10298 extended the Rain of Gore entry to draws, renaming
    it
    `docs/decisions/which-spell-or-ability-causes-a-gain-or-a-draw-a-replacement-substitutes.md`.
  - Wire-format changes: #10288 (`Modification.LethalDamageByPower`,
    `ProjectedCharacteristics.lethalDamageByPower`), #10291
    (`DrawR.sourceKeyword` and `sourceFilter`), #10292
    (`DiscardTrigger.frequency`), #10294 (tag `CardsDiscardedThisTurn`
    became `CardsDiscarded`, an object; `WhichTurn.ThisGame`), #10295
    (`EntryRewrite.ChoiceOfCounters`), #10299
    (`ChosenCardInGraveyard.differentIn`), #10300 (tags
    `TimesTappedThisTurn`, `TimesAttackedThisTurn` and `TimesThisTurn`
    became `TimesHappened`; `Happening.Mutated`).
