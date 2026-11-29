# Throne of Eldraine census

The Throne of Eldraine (ELD) cards not yet in the pool, and which wait on a
capability. Derived 2026-11-29 from MTGJSON's set list (AllPrintings of
2026-11-24) against `data/cards/` at 75fee122 (census #10338, tracker
#10337). The set list is `data/decks/sets/eld/all.txt`, which the suite
reads, so every card of the set stays in the pool.

ELD has 285 whole card names from 337 `normal` and 120 `adventure`
printings; the set list holds the 285. The census counted 224 missing: 197
`normal` and 27 `adventure`.

| Place | Cards |
| --- | --- |
| Translated (census PR) | 45 |
| Batches #10341 through #10349 | 177 |
| Capability issues #10339 and #10340 | 2 (2 issues) |

- Trend: the first dry run translated 45 of the 224 missing; 2 cards (2
  issues) needed a capability: #10339 Drown in the Loch, then #10340
  Irencrag Feat, hardest first.
- No ELD card's whole text is keywords. The translator was not widened. It
  does not take the `adventure` layout (27 cards, each written as Wilds of
  Eldraine's adventurers are), and its other skips were spread thin.
- Shapes no pool card wrote, first written by one batch and linked as
  blocking the later ones: adamant on an entry replacement (Ardenvale
  Paladin, #10341), blocking #10342, #10343, #10344 and #10349; adamant over
  any color (Clockwork Servant, #10342), blocking #10344.

## Decks

None is committed: decks are optional, so `data/decks/sets/eld/` holds only
the set list, 285 names.

## How it went

Finished 2026-11-29.

| Route | Cards | PRs |
| --- | --- | --- |
| Translated (census) | 45 | #10350 |
| Batches | 176 | #10351 (20), #10359 (20), #10357 (20), #10364 (20), #10353 (20), #10352 (20), #10354 (20), #10355 (20), #10358 (16) |
| Behind a capability | 3 | below |

- Census trend: the first dry run translated 45 of the 224 missing; 2
  needed a capability. Batches overturned one verdict: batch 9 sent Vantress
  Gargoyle to #10356, which landed without an engine change (#10360: the
  attack gate already read per defending player; a lint narrowed).
- Capability issues, hardest first: #10339 Drown in the Loch (#10365),
  #10340 Irencrag Feat (#10361), #10356 Vantress Gargoyle (#10360).
- Filed along the way: #10356 (batch verdict, above), #10378 (audit fix,
  below).
- Process, two changes from Theros Beyond Death's run:
  - Capabilities ran beside batches: the census-filed #10339 and #10340, and
    the batch-filed #10356, were labelled while batches were still in
    flight, not after every batch closed.
  - Every batch body said a card leaves the batch only if the batch tried it
    and it needs an engine change. Eight of nine batches finished whole;
    batch 9 left one card, Vantress Gargoyle, which then needed none.
- Audits: 2 of 3 capability PRs, by subagent; one found a rules defect.
  Reviewed inline: #10351, #10352, #10353, #10354, #10355, #10357, #10360
  and #10380. Skipped the census, #10358, #10359 and #10364 (card data and
  scenarios). Each is recorded on #10337.
  - #10361 (Irencrag Feat): under Grand Melee the cast offset was a position
    in the merged running-turn log, which shrinks when a turn closes, and
    two of the new lint's three arms were unproved; fix #10378, merged as
    #10380 (the offset became an `EventGroup` watermark).
  - #10365 (Drown in the Loch): clean. Two test gaps carried to the finish,
    which adds them (below).
- Scenarios the units deferred, added by the finish, each proved by a data
  mutation of the card:
  - Banish into Fable cast from the library with Future Sight makes no copy
    (batch 1, #10351).
  - Doom Foretold can't take a token, so a player whose only nonland
    permanent is one pays the rest (batch 2, #10359).
  - Drown in the Loch reads a stolen creature's controller's graveyard, not
    its owner's, the two on opposite sides of its mana value (#10365's
    audit).
  - Drown in the Loch's resolution re-check: exiling the target's
    controller's graveyard in response makes the target illegal; exiling
    only the caster's leaves it legal (#10365's audit).
- Models: batches on Sonnet at medium effort (`claude-sonnet`); the census,
  every capability, the fix and the finish on Opus (`claude`), whose effort
  was not recorded. Per batch PR:

  | PR | Batch | Model | Cards | Cache read | Turns | Wall clock |
  | --- | --- | --- | --- | --- | --- | --- |
  | #10351 | 1 (#10341) | Sonnet | 20 of 20 | 20.2M | 140 | 23 min |
  | #10359 | 2 (#10342) | Sonnet | 20 of 20 | 27.0M | 177 | 28 min |
  | #10357 | 3 (#10343) | Sonnet | 20 of 20 | 13.2M | 91 | 19 min |
  | #10364 | 4 (#10344) | Sonnet | 20 of 20 | 22.9M | 154 | 33 min |
  | #10353 | 5 (#10345) | Sonnet | 20 of 20 | 26.5M | 180 | 28 min |
  | #10352 | 6 (#10346) | Sonnet | 20 of 20 | 20.3M | 143 | 28 min |
  | #10354 | 7 (#10347) | Sonnet | 20 of 20 | 24.4M | 161 | 30 min |
  | #10355 | 8 (#10348) | Sonnet | 20 of 20 | 29.3M | 186 | 32 min |
  | #10358 | 9 (#10349) | Sonnet | 16 of 17 | 15.3M | 115 | 22 min |

- Cost: 317.4M cache read, 3.39M cache write, 1282k output and 2506 turns
  over all 14 unit PRs' recorded sessions; 375 session-minutes in all. The
  finish unit's is on its own PR. Wall clock ~4.5h, from the tracker's
  opening (2026-11-29 18:40 UTC) to the last unit's merge (#10380,
  2026-11-29 23:09 UTC), then the finish.
- War of the Spark (tracker #10362) ran in a separate orchestrator session
  overlapping this one.
- `data/legalities.json`: regenerated by the finish's `parun ingest`, from
  MTGJSON of 2026-11-24. It gained 196 rows and lost none: 159 ELD names and
  the 37 War of the Spark cards #10379 added. Batch 7 (#10354) had already
  committed 65 ELD rows, so every ELD name now has one. It restamped no card.
- Owner review:
  - Wire-format change: #10361 and #10380 gave `CantCastMoreThan` a
    `counted` field (`CastsCounted`: `EachTurn` | `FromNow` |
    `Since EventGroup`), a lint keeping `Since` out of card data.
  - #10365 made `Filter.Context.slotAmount` take the candidate's controller.
