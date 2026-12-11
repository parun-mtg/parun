# Coldsnap census

The Coldsnap (CSP) cards not yet in the pool, and which wait on a capability.
Derived 2026-12-11 from MTGJSON's set list (AllPrintings 5.3.0+20261210)
against `data/cards/`. The set list is `data/decks/sets/csp/all.txt`, which the
suite reads, so every card of the set stays in the pool.

## Needs a capability

Nothing: every Coldsnap card is in the pool.

## How it went

Finished 2026-12-11.

| Route | Cards | PRs |
| --- | --- | --- |
| Translated (census) | 34 | #12113 |
| Batches | 86 | #12117, #12123, #12121, #12120, #12125 |
| Behind a capability | 10, plus 0 from other sets | below |

- Census trend: the first dry run translated 34 of the 130 missing; 10 needed a
  capability. Batch 1 took the 17 cards of a shared shape; the four name runs
  took 69.
- Capability issues, hardest first: #12105 Sheltering Ancient, Wall of Shards
  (#12119), #12102 Hibernation's End, Balduvian Fallen (#12126), #12106 Braid
  of Fire, Herald of Leshrac (#12134), #12103 Shape of the Wiitigo (#12118),
  #12104 Haakon, Stromgald Scourge (#12116), #12107 Jötun Grunt (#12135),
  #12101 Lightning Storm (#12115).
- Filed along the way: #12122 (Cover of Winter's shared ceiling) and its chain
  #12140, #12141, #12143, #12173; #12124 (Haakon scenarios); #12127 (Grand
  Melee turns); #12130 (Hibernation's End payer); #12131 (repeated payments,
  range of influence, two misencoded cards).
- Audits: 6 of 7 capability PRs by an Opus subagent, plus the Cover of Winter
  fix chain's passes; 6 PRs found rules defects. Skipped as card data (#12113, #12117, #12121, #12120, #12125,
  #12123, #12128); reviewed inline (#12115, #12129, #12136, #12180).
  - #12118: a Grand Melee rules defect, filed as #12127.
  - #12126: Hibernation's End paid by the wrong player after a control change,
    filed as #12130.
  - #12119: repeated-payment reading, range of influence, `criteriaOf` and two
    misencoded cards, filed as #12131.
  - #12132: the Cover of Winter ceiling skipped when a replacement raises the
    damage, filed as #12140.
  - #12142: later settle rounds reserve and divide the full X, filed as #12143.
  - #12147 and #12165: a middle raised hit took a later hit's share, filed as
    #12173.
- Cost: the PRs' `Cost:` lines sum to 298.8M cache-read (22 PRs; audit
  subagents' costs not recorded), 10.2h of unit time. Wall clock ~9h, from the
  census tracker's opening to #12173's close, units in parallel.
- Owner review:
  - #12135: `docs/decisions/` entry on who orders cards a cost puts on a
    library's bottom.
  - #12136: `docs/decisions/` entry that each age counter's payment is its own
    event.
  - #12142: `docs/decisions/` entry on the Cover of Winter damage ceiling.
