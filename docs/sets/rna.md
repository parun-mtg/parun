# Ravnica Allegiance census

The Ravnica Allegiance (RNA) cards not yet in the pool, and which wait on a
capability. Derived 2026-11-30 from MTGJSON's set list (AllPrintings of
2026-11-24) against `data/cards/` at 8f748516 (census #10417, tracker
#10416). The set list is `data/decks/sets/rna/all.txt`, which the suite
reads, so every card of the set stays in the pool.

RNA has 268 whole card names from 273 printings, 263 `normal` and 10 `split`;
the set list holds the 268. The census counted 201 missing.

| Place | Cards |
| --- | --- |
| Translated (census PR) | 57 |
| Batches #10425 through #10431 | 137 |
| Capability issues #10418 through #10424 | 7 (7 issues) |

- Trend: the first dry run translated 57 of the 201 missing; 7 cards (7
  issues) needed a capability: #10418 Rakdos, the Showstopper, #10419
  Biomancer's Familiar, #10420 Lavinia, Azorius Renegade, #10421 Verity
  Circle, #10422 Mirror March (blocked by #10418, both edit `FlipCoin`),
  #10423 Forbidding Spirit, then #10424 Font of Agonies, hardest first.
- No RNA card's whole text is keywords. The translator was not widened: its
  rejections spread over many nodes, the largest Adapt (9) and Spectacle
  (8), each already written by a pool card. It skips split layout, so the
  split cards went to batches.
- Shape-first batches: batch 1 (#10425) held the two shapes no pool card
  wrote, addendum (nine cards) and "if its spectacle cost was paid" (Rafter
  Demon, Rix Maadi Reveler). No name run used either, so none was blocked.
  Batches 2 through 7 were name runs of 21.
- WAR overlap: this finish waited on War of the Spark's (#10413), since both
  regenerate `data/legalities.json`. No RNA capability shared a function or
  type with an open WAR one.

## Decks

None is committed: decks are optional, so `data/decks/sets/rna/` holds only
the set list, 268 names.

## How it went

Finished 2026-11-30.

| Route | Cards | PRs |
| --- | --- | --- |
| Translated (census) | 57 | #10432 |
| Batches | 136 | #10434 (11), #10441 (21), #10443 (21), #10435 (21), #10447 (21), #10450 (20), #10451 (21) |
| Behind a capability | 8 | below |

- Census trend: the first dry run translated 57 of the 201 missing; 7
  needed a capability. Batches overturned one verdict: batch 6 sent Rumbling
  Ruin to its own issue (#10448).
- Capability issues, hardest first: #10418 Rakdos, the Showstopper
  (#10439), #10419 Biomancer's Familiar (#10438), #10420 Lavinia, Azorius
  Renegade (#10442), #10421 Verity Circle (#10440), #10422 Mirror March
  (#10452), #10423 Forbidding Spirit (#10436), #10424 Font of Agonies
  (#10445); then the batch-filed #10448 Rumbling Ruin (#10453).
- Filed along the way: #10448 (batch verdict, above); #10446, #10454,
  #10455 and #10457 (audit fixes, below); #10433 (War Tax, a Mercadian
  Masques card, filed by #10436 and left off the tracker). Closed as not
  planned: #10437 (translate and render adapt; translator and renderer
  coverage is parked) and #10444 (legalities for the census cards; this
  finish regenerated them).
- Process, the owner's rules for this run:
  - Batches cut shape-first, carrying the remainder and grep sentences
    (`docs/agents/orchestrating.md`, from #10414).
  - Capabilities were labelled as filed, not after the batches, once a
    batch-filed one's body was at template and the pool grepped for a card
    already writing its clause.
  - Every batch but batch 6 finished whole.
- Audits: 6 of 8 capability PRs, by subagent; one found rules defects.
  Reviewed inline: #10434, #10435, #10439, #10441, #10443, #10447, #10449,
  #10450, #10451, #10453, #10456, #10458 and #10459. Skipped the census
  (#10432, card data and scenarios). Each is recorded on #10416.
  - #10438 (Biomancer's Familiar): eleven pool adapt cards still wrote the
    old counter-gated clause, so the Familiar's {T} did nothing for them;
    and the Familiar's, Training Grounds' and Heartstone's cost reduction
    was not confined to the battlefield, so cycling from hand was reduced.
    Fix #10454, merged as #10459 (every adapt card on `Effect.Adapt`, a lint
    against the old shape, and the battlefield conjunct on every
    type-filtered activation-cost modifier).
  - #10436 (Forbidding Spirit): no rules defect; a test gap, no attack
    between the Spirit's turn and its controller's next. Fix #10446, merged
    as #10449.
  - #10442 (Lavinia, Azorius Renegade): no rules defect; a test gap, no
    scenario has Lavinia's controller cast. Fix #10457, merged as #10458.
  - #10452 (Mirror March): no defect on a printed board; two unprinted
    coin-flip shapes card data could write. Fix #10455, merged as #10456
    (two lints).
  - #10440 (Verity Circle) and #10445 (Font of Agonies): clean.
- Scenarios the units deferred: none. Renderer wording was deferred for the
  cards `data/oracle-unrendered/` marks, 140 of the set's 268 names (batch
  1's addendum and spectacle-paid cards among them).
- Models: batches on Sonnet (`claude-sonnet`); the census, every
  capability, every fix and the finish on Opus (`claude`). Effort was not
  recorded. Per batch PR:

  | PR | Batch | Model | Cards | Cache read | Turns | Wall clock |
  | --- | --- | --- | --- | --- | --- | --- |
  | #10434 | 1 (#10425) | Sonnet | 11 of 11 | 7.5M | 74 | 19 min |
  | #10441 | 2 (#10426) | Sonnet | 21 of 21 | 15.1M | 110 | 31 min |
  | #10443 | 3 (#10427) | Sonnet | 21 of 21 | 20.5M | 137 | 35 min |
  | #10435 | 4 (#10428) | Sonnet | 21 of 21 | 18.0M | 134 | 22 min |
  | #10447 | 5 (#10429) | Sonnet | 21 of 21 | 19.4M | 133 | 19 min |
  | #10450 | 6 (#10430) | Sonnet | 20 of 21 | 21.1M | 134 | 30 min |
  | #10451 | 7 (#10431) | Sonnet | 21 of 21 | 21.0M | 142 | 37 min |

- Cost: 302.3M cache read, 3.71M cache write, 1270k output and 2359 turns
  over all 20 unit PRs' recorded sessions; 507 session-minutes in all. The
  finish unit's is on its own PR. Wall clock ~4.2h, from the tracker's
  opening (2026-11-30 02:21 UTC) to the last unit's merge (#10459,
  2026-11-30 06:32 UTC), then the finish. Weekly quota: not recorded.
- `data/legalities.json`: regenerated by the finish's `parun ingest`, from
  MTGJSON of 2026-11-29. It gained 91 rows, 90 RNA names and Rhoda, Geist
  Avenger (added beside Verity Circle in #10440), and lost or changed none;
  every RNA name now has one. It restamped no card's `oracleText`.
- Owner review:
  - #10445 added the `docs/decisions.md` entry "How much life a replaced
    payment pays". The auditor notes it does not name a third reading, that
    a payment Bloodletter doubles is no longer a payment at all under CR
    614.6, and that it overstates Ashiok's ruling.
  - #10452 added the `docs/decisions.md` entry "Which of Mirror March's
    flips Edgar's statement reaches". The auditor reads it as forced by
    Edgar's own wording, so it would belong at the code site instead.
