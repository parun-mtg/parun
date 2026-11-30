# War of the Spark census

The War of the Spark (WAR) cards not yet in the pool, and which wait on a
capability. Derived 2026-11-29 from MTGJSON's set list (AllPrintings of
2026-11-24) against `data/cards/` at 60fbd6cf (census #10363, tracker
#10362). The set list is `data/decks/sets/war/all.txt`, which the suite
reads, so every card of the set stays in the pool.

WAR has 265 whole card names from 311 `normal` printings; the set list holds
the 265. The census counted 202 missing, every one `normal`.

| Place | Cards |
| --- | --- |
| Translated (census PR) | 37 |
| Batches #10369 through #10377 | 163 |
| Capability issues #10367 and #10368 | 2 (2 issues) |

- Trend: the first dry run translated 37 of the 202 missing; 2 cards (2
  issues) needed a capability: #10367 Tamiyo, Collector of Tales, then
  #10368 Storrev, Devkarin Lich, hardest first.
- No WAR card's whole text is keywords. The translator was not widened. Its
  largest skip was planeswalkers (32 of 165 rejections), which it takes
  none of; they were hand-written per card.
- Shape-first batches (a trial): batch 1 (#10369) held every card first
  writing a shape no pool card wrote, so no later batch was blocked. The
  shapes: "... if you control a [Name] planeswalker" on a spell (the five
  Triumphs), and "Zombie tokens you control have [keyword]" (Dreadhorde
  Twins, Eternal Skylord). Batches 2 through 9 were name runs of 19 or 20.
- ELD overlap: Tamiyo (#10367) was blocked by Throne of Eldraine's #10340,
  which also edited `PlayerEffect`; this finish waited on ELD's (#10383),
  since both regenerate `data/legalities.json`.

## Decks

None is committed: decks are optional, so `data/decks/sets/war/` holds only
the set list, 265 names.

## How it went

Finished 2026-11-30.

| Route | Cards | PRs |
| --- | --- | --- |
| Translated (census) | 37 | #10379 |
| Batches | 155 | #10385 (7), #10393 (20), #10387 (18), #10400 (18), #10386 (19), #10389 (19), #10398 (16), #10391 (19), #10405 (19) |
| Behind a capability | 10 | below |

- Census trend: the first dry run translated 37 of the 202 missing; 2
  needed a capability. Batches overturned eight verdicts, sending a card
  each to its own issue; four of those then landed with no engine change:
  - Oath of Kaya (batch 7, #10396): the reported trigger bug did not
    reproduce; the batch's fixture planeswalker had no loyalty.
  - Karn, the Great Creator (batch 5, #10384): `ChosenPermanents` with
    `zone: Exile` already expressed the -2.
  - Ugin, the Ineffable (batch 9, #10404): the leave trigger is a delayed
    trigger over the bound slots, Mechtitan Core's shape.
  - Feather, the Redeemed (batch 4, #10399): only a test-suite lint
    changed.
- Capability issues, hardest first: #10367 Tamiyo, Collector of Tales
  (#10392), #10368 Storrev, Devkarin Lich (#10390); then the batch-filed, in
  the order labelled: #10396 Oath of Kaya (#10401), #10382 Deliver Unto Evil
  (#10403), #10395 Rescuer Sphinx (#10406), #10394 Price of Betrayal
  (#10408), #10388 Mowu, Loyal Companion (#10407), #10399 Feather, the
  Redeemed (#10409), #10404 Ugin, the Ineffable (#10411), #10384 Karn, the
  Great Creator (#10412).
- Filed along the way: #10382, #10384, #10388, #10394, #10395, #10396,
  #10399 and #10404 (batch verdicts, above), #10402 (audit fix, below).
- Process, the owner's rules for this run:
  - A batch left a card only if it tried writing it with today's DSL and it
    needed an engine change. Three of nine batches finished whole (1, 2 and
    8); half the eight cards left then needed none (above).
  - Capabilities were labelled as filed, not after the batches.
  - Shape-first batches: batch 1 finished all 7 cards, and no batch was
    blocked by another.
- Audits: 2 of 10 capability PRs, by subagent; one found a rules defect.
  Reviewed inline: #10385, #10386, #10387, #10389, #10390, #10391, #10393,
  #10398, #10400, #10401, #10403, #10405, #10406, #10408, #10410, #10411 and
  #10412. Skipped the census (#10379, card data and scenarios) and #10409 (a
  test-suite lint only). Each is recorded on #10362.
  - #10392 (Tamiyo, Collector of Tales): the new refusal read the ambient
    cause, so a Saga's state-based sacrifice inside Time Stop's resolution
    looped the game to a draw, and devour and Heart of Yavimaya's entry
    sacrifices were refused under an opponent's reanimation; fix #10402,
    merged as #10410 (state-based actions run with no cause; entry
    sacrifices run as their own row's effect).
  - #10407 (Mowu, Loyal Companion): clean. All 24 pool `CounterR` rows'
    `onWhat` read characteristics only, so none reads differently.
- Scenarios the units deferred: none. Renderer wording was deferred for the
  cards `data/oracle-unrendered/` marks (batch 1's six, batch 3's thirteen,
  Deliver Unto Evil, Price of Betrayal and Storrev among them).
- Models: batches on Sonnet (`claude-sonnet`); the census, every
  capability, the fix and the finish on Opus (`claude`). Effort was not
  recorded. Per batch PR:

  | PR | Batch | Model | Cards | Cache read | Turns | Wall clock |
  | --- | --- | --- | --- | --- | --- | --- |
  | #10385 | 1 (#10369) | Sonnet | 7 of 7 | 8.3M | 80 | 18 min |
  | #10393 | 2 (#10370) | Sonnet | 20 of 20 | 14.2M | 200 | 30 min |
  | #10387 | 3 (#10371) | Sonnet | 18 of 19 | 19.5M | 131 | 25 min |
  | #10400 | 4 (#10372) | Sonnet | 18 of 19 | 29.5M | 194 | 40 min |
  | #10386 | 5 (#10373) | Sonnet | 19 of 20 | 21.1M | 149 | 25 min |
  | #10389 | 6 (#10374) | Sonnet | 19 of 20 | 25.5M | 205 | 27 min |
  | #10398 | 7 (#10375) | Sonnet | 16 of 19 | 37.5M | 215 | 35 min |
  | #10391 | 8 (#10376) | Sonnet | 19 of 19 | 31.0M | 207 | 27 min |
  | #10405 | 9 (#10377) | Sonnet | 19 of 20 | 27.7M | 179 | 35 min |

- Cost: 361.9M cache read, 4.47M cache write, 1414k output and 2927 turns
  over all 21 unit PRs' recorded sessions; 513 session-minutes in all. The
  finish unit's is on its own PR. Wall clock ~3.75h, from the tracker's
  opening (2026-11-29 21:48 UTC) to the last unit's merge (#10412,
  2026-11-30 01:33 UTC), then the finish. Weekly quota: 59% at the start,
  63% at the finish, about 4%; Throne of Eldraine's run (#10337) overlapped
  this one, so the change is approximate.
- `data/legalities.json`: regenerated by the finish's `parun ingest`, from
  MTGJSON of 2026-11-29. It gained 165 rows, every one a WAR name, and lost
  or changed none; every WAR name now has one. It restamped four WAR
  planeswalkers' `oracleText` to MTGJSON's bracketed loyalty costs (The
  Wanderer, Tibalt, Rakish Instigator, Vivien, Champion of the Wilds and
  Vraska, Swarm's Eminence), and no card outside the set.
- Owner review:
  - #10410 extended the `docs/decisions.md` entry "Which spell or ability
    causes a gain or a draw a replacement substitutes" to cover sacrifices.
