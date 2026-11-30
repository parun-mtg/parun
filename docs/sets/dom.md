# Dominaria census

The Dominaria (DOM) cards not yet in the pool, and which wait on a
capability. Derived 2026-11-30 from MTGJSON's set list (AllPrintings of
2026-11-24) against `data/cards/` at 20a2d179b (census #10502, tracker
#10501). The set list is `data/decks/sets/dom/all.txt`, which the suite
reads, so every card of the set stays in the pool.

DOM has 265 whole card names from 280 printings, 266 `normal` (the basic
lands printed four times each) and 14 `saga`; the set list holds the 265. The
census counted 185 missing, 11 of them Sagas.

| Place | Cards |
| --- | --- |
| Translated (census PR) | 44 |
| Batches #10505 through #10511 | 139 |
| Capability issues #10503 and #10504 | 2 (2 issues) |

- Trend: the first dry run translated 44 of the 185 missing; 2 cards (2
  issues) needed a capability: #10503 Firesong and Sunspeaker, then #10504
  Demonlord Belzenlok, hardest first.
- No shape-first batch 1: historic (Jhoira, Weatherlight Captain), kicked
  conditions (Thieving Skydiver), the Wizard cost reduction (Arcane
  Epiphany), legendary sorcery (Urza's Ruinous Blast), Saga chapters (All
  Good Things) and the Saproling token (Spore Swarm, added by the census)
  were all written. The seven batches were name runs of 19 or 20, none
  blocked.
- GRN overlap: #10465 (Beamsplitter Mage) and its fix #10500 were in
  flight; no DOM capability edited `Resolve.Slots` or
  `Filter.CouldBeTargetedBy`.

## Decks

None is committed: decks are optional, so `data/decks/sets/dom/` holds only
the set list, 265 names.

## How it went

Finished 2026-11-30.

| Route | Cards | PRs |
| --- | --- | --- |
| Translated (census) | 44 | #10513 |
| Batches | 138 | #10523 (19), #10525 (20), #10524 (20), #10521 (20), #10522 (20), #10520 (20), #10519 (19) |
| Behind a capability | 3 | below |

- Census trend: the first dry run translated 44 of the 185 missing; 2
  needed a capability. Batches overturned one verdict: batch 1 sent Aryel,
  Knight of Windgrace to its own issue (#10517).
- Capability issues, hardest first: #10503 Firesong and Sunspeaker (#10518,
  then fixes #10529 as #10531, #10530 as #10536, #10534 as #10537, and
  #10535 as #10538), #10504 Demonlord Belzenlok (#10515, then fix #10526 as
  #10527); then the batch-filed #10517 Aryel, Knight of Windgrace (#10528,
  then fix #10532 as #10533).
- Filed along the way: #10517 (batch verdict, above); #10526, #10529,
  #10532 and #10534 (audit fixes, below); #10530 (Reverse Damage's
  prevention-rider gain, the lower-confidence case in #10529's body, filed
  by #10529's unit); #10535 (chained-replacement causes, filed off the
  tracker as `needs-planning`; the owner decided it and it merged as
  #10538); #10554 (15 pool cards whose Oracle text MTGJSON reworded, filed
  by this finish). The `claude` label fired twice on #10530 and on #10532:
  on #10532 the second session reached the same fix and stood down; on
  #10530 it pushed nothing and flagged a latent mana-ability kind leak,
  folded into #10534.
- Process, the owner's rules for this run: batches cut shape-first,
  carrying the remainder and grep sentences; capabilities labelled as
  filed, once at template and the pool grepped for a card already writing
  the clause; a cap of 10 in flight, audit subagents included. Every batch
  but batch 1 finished whole.
- Audits: 3 of 3 capability PRs, plus fixes #10531 and #10536 with #10537
  (one audit), by subagent; three found rules defects. Reviewed inline:
  #10519, #10520, #10524, #10527 and #10533; #10521, #10522, #10523 and
  #10525 were card data only. Skipped the census (#10513, card data and
  scenarios). #10538, off the tracker, was not reviewed there. Each is
  recorded on #10501.
  - #10518 (Firesong and Sunspeaker): a gain a replacement substitutes for
    a white spell's instruction (Words of Worship and Revitalize) got the
    row's cause, against the card's ruling. Fix #10529, merged as #10531.
  - #10528 (Aryel): `boundReadsX` read only a slot's amount, so the per-X
    gate never ran for an X-reading filter and the ability was offered
    where no X made it legal. Fix #10532, merged as #10533.
  - #10531 (Firesong's first fix): queued replacement riders (The Darkness
    Crystal, Enduring Angel) ran under the row's cause. Fix #10534, merged
    as #10537; chained replacements went to the owner as #10535.
  - #10515 (Belzenlok): no rules defect; the scenario's loop never crossed
    mana value 4 or 3. Fix #10526, merged as #10527.
  - #10536 with #10537 (rider causes): clean; two unobservable notes, no
    issue.
- Scenarios the units deferred: #10538's for its unobserved sibling sites.
  Renderer wording was deferred for the cards `data/oracle-unrendered/`
  marks, 148 of the set's 265 names. A cost's life gain gets no cause
  (#10518; no white instant or sorcery has such a cost).
- Models: batches on Sonnet (`claude-sonnet`); the census, every
  capability, every fix and the finish on Opus (`claude`). Effort was not
  recorded. Per batch PR:

  | PR | Batch | Model | Cards | Cache read | Turns | Wall clock |
  | --- | --- | --- | --- | --- | --- | --- |
  | #10523 | 1 (#10505) | Sonnet | 19 of 20 | 17.4M | 110 | 32 min |
  | #10525 | 2 (#10506) | Sonnet | 20 of 20 | 27.4M | 158 | 50 min |
  | #10524 | 3 (#10507) | Sonnet | 20 of 20 | 33.6M | 202 | 38 min |
  | #10521 | 4 (#10508) | Sonnet | 20 of 20 | 18.7M | 135 | 30 min |
  | #10522 | 5 (#10509) | Sonnet | 20 of 20 | 19.6M | 131 | 31 min |
  | #10520 | 6 (#10510) | Sonnet | 20 of 20 | 26.7M | 248 | 29 min |
  | #10519 | 7 (#10511) | Sonnet | 19 of 19 | 18.4M | 132 | 28 min |

- Cost: 290.3M cache read and 2163 turns over all 17 unit PRs' recorded
  sessions (#10538 included); 2.83M cache write and 1098k output over the
  16 that recorded them unambiguously (#10520's are not); 421
  session-minutes in all. The finish unit's is on its own PR. Wall clock
  ~5.7h, from the tracker's opening (2026-11-30 12:15 UTC) to the last
  unit's merge (#10537, 2026-11-30 17:55 UTC), then the finish. Weekly
  quota: not recorded.
- `data/legalities.json`: regenerated by the finish's `parun ingest`, from
  MTGJSON AtomicCards of 2026-11-30. It gained 141 rows, all DOM names,
  and lost or changed none; every DOM name now has one. It stamped Naban,
  Dean of Iteration's empty `oracleText` (#10521), and its restamps of 15
  other cards were left out, filed as #10554.
- Owner review:
  - The `docs/decisions.md` entry "Which spell or ability causes a gain or
    a draw a replacement substitutes", revised by #10531, #10536, #10537 and
    #10538.
  - Wire-format changes: #10515 `RepeatIf.across`; #10518 `LifeChange`
    gains `causedBy`, `Cause` gains `kind`, `CausedBy` gains `sourceKind`
    and `sourceFilter`; #10536 `PreventionRider` gains `kind`; #10537
    `PendingReplacementEffect` gains `replaced`.
