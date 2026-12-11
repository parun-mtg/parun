# Zendikar Rising census

The Zendikar Rising (ZNR) cards not yet in the pool, and which wait on a
capability. Derived 2026-11-28 from MTGJSON's set list (AllPrintings of
2026-11-27) against `data/cards/` at 921f0f3e (census #10175, tracker
#10174). The set list is `data/decks/sets/znr/all.txt`, which the suite
reads, so every card of the set stays in the pool.

ZNR has 270 whole card names from 339 `normal` and 106 `modal_dfc`
printings; the set list holds the 270, each modal double-faced card by
MTGJSON's joined name. The census counted 230 missing (32 modal
double-faced).

| Place | Cards |
| --- | --- |
| Translated (census PR) | 35 |
| Batches #10188 through #10197 | 189 (32 modal double-faced, 3 planeswalkers) |
| Capability issues #10182 through #10187 | 6 (6 issues) |

- Trend: the first dry run translated 35 of the 230 missing; 6 cards (6
  issues) needed a capability.
- No ZNR card's whole text is keywords. Translate skips every `modal_dfc`
  card and stops at planeswalker loyalty fields, so those were hand-written.
  Kicker (15 rejections) was translate's commonest blocking node; the
  translator was not widened.
- No shape new to the pool spanned two batches, and no two capability issues
  shared an edit site, so the census added no blocked-by links.

## Decks

None is committed: decks are optional, so `data/decks/sets/znr/` holds only
the set list, 270 names.

## How it went

Finished 2026-11-28.

| Route | Cards | PRs |
| --- | --- | --- |
| Translated (census) | 35 | #10198 |
| Batches | 186 | #10209 (1), #10216 (18), #10211 (6), #10225 (13), #10213 (2), #10228 (17), #10214 (5), #10221 (13), #10217 (19), #10222 (19), #10223 (19), #10220 (19), #10227 (19), #10231 (16) |
| Behind a capability | 9, plus 1 from another set | below |

- Census trend: the first dry run translated 35 of the 230 missing; 6
  needed a capability. Batches overturned three more verdicts: batch 2 sent
  Confounding Conundrum to #10215, batch 10 Thieving Skydiver to #10229 and
  Vine Gecko to #10230. Batch 9 added Stonework Packbeast and filed its
  layer-4 order as #10226.
- Batch remainders: #10208 (refiled as #10218), #10210 and #10212 took the
  cards of four Sonnet sessions that stopped early (below).
- Capability issues, hardest first: #10226 Stonework Packbeast (#10236,
  which also added Conspiracy, MMQ, as the type-setting side), #10230 Vine
  Gecko (#10232), #10182 Moraug, Fury of Akoum (#10235), #10185 Yasharn,
  Implacable Earth (#10234), #10183 Angel of Destiny (#10233), #10229
  Thieving Skydiver (#10240), #10186 Lullmage's Domination (#10245), #10184
  Iridescent Hornbeetle (#10246), #10187 Nahiri's Lithoforming (#10248),
  #10239 (#10249, a card lint only), #10215 Confounding Conundrum (#10251).
- Filed along the way: #10215, #10226, #10229, #10230 (batch verdicts,
  above), #10239 (an `AmountInSlot X` enters-trigger target filter, from
  #10240), #10237, #10238, #10242 and #10247 (audit fixes, below).
- Fix issues: #10237 Angel of Destiny's `AttackTense` duplicated
  `AttackedDuring`, and a comment claimed coverage no test gave (#10241);
  #10238 a forage cost still sacrificed a Food under Yasharn (#10243);
  #10242 Blood Moon's strip dropped a characteristic-defining ability that
  applied first (#10244); #10247 Lullmage's Domination left controller
  versus owner unobserved, and its aiming check reached non-target slots
  (#10250). Each got one fix round and no audit of its own.
- Audits: 6 of 11 capability PRs, by subagent; 2 found rules defects.
  Reviewed inline: #10216, #10220, #10221, #10222, #10225, #10228, #10235,
  #10243, #10244, #10248 and #10251. Skipped the census, eight batches,
  #10240, #10241, #10249 and #10250 (card data, scenarios, a lint or one
  fix round). Each is recorded on #10174.
  - #10234: a forage cost still sacrificed a Food under Yasharn, filed
    #10238.
  - #10236: Blood Moon's land-type strip still dropped a CDA that applied
    first, filed #10242.
  - #10233, #10245: no rules defect; a duplicate type, an unproved comment
    and an unobserved reading, filed #10237 and #10247.
  - #10232, #10246: clean.
- Model trial: batches 2, 3 (#10190, then its remainder #10210), 5 and 10,
  and the first units of batches 1 and 4 (#10188, #10208, #10191), ran on
  Sonnet; the rest, and every capability and fix, on Opus. Four Sonnet
  sessions stopped early citing a turn budget they had not reached (#10209,
  #10211, #10213, #10214); their remainders were refiled, and #10224 removed
  the unit turn budget from the agent docs. Per batch PR (model, effort,
  cards, cache read, turns, wall clock); Opus effort was not recorded:
  - #10209 (#10188): Sonnet, medium, 1, 1.6M, 24, 8 min.
  - #10211 (#10190): Sonnet, medium, 6, 4.7M, 59, 10 min.
  - #10213 (#10191): Sonnet, medium, 2, 2.8M, 37, 14 min.
  - #10214 (#10208): Sonnet, medium, 5, 1.6M, 23, 7 min.
  - #10216 (#10189): Sonnet, medium, 18, 16.6M, 134, 30 min.
  - #10217 (#10192): Sonnet, medium, 19, 24.2M, 155, 35 min.
  - #10225 (#10210): Sonnet, high, 13, 24.8M, 171, 28 min.
  - #10231 (#10197): Sonnet, high, 16, 54.8M, 253, 42 min.
  - #10220 (#10195): Opus, 19, 19.6M, 141, 34 min.
  - #10221 (#10218): Opus, 13, 12.5M, 104, 22 min.
  - #10222 (#10193): Opus, 19, 40.9M, 435 (four subagents), 42 min.
  - #10223 (#10194): Opus, 19, 22.4M, 158, 47 min.
  - #10227 (#10196): Opus, 19, 19.6M, 141, 28 min.
  - #10228 (#10212): Opus, 17, 15.6M, 120, 24 min.

  At API list prices a Sonnet token costs half an Opus one, cache reads
  included.
- Cost: 474.3M cache read, 6.01M cache write, 1907k output over all 30 unit
  PRs; 3837 turns over the 29 that recorded them (#10244 did not); 860
  session-minutes in all. The finish unit's is on its own PR. Wall clock
  ~8.3h, from the tracker's opening (2026-11-28 13:46 UTC) to the last
  unit's merge (#10251, 2026-11-28 22:04 UTC), then the finish.
- `data/legalities.json`: regenerated by the finish's `parun ingest`, from
  MTGJSON of 2026-11-24. It gained 231 rows and lost none: the 230 ZNR
  names the census counted missing and Conspiracy (#10236). The other 40
  ZNR names, reprints or cards already in the pool, had rows; every ZNR
  name now has one. It wrote no card. It restamped one `oracleText`, Valki,
  God of Lies // Tibalt, Cosmic Impostor's bracketed loyalty costs, which
  do not match Scryfall and were reverted.
- Owner review:
  - `docs/decisions/`: #10244 added
    `docs/decisions/whether-a-land-subtype-setter-strips-a-characteristic-defining-ability-that-applied-first.md`.
  - Wire-format changes: #10232 (`SpellWasCast.paidCosts`), #10233
    (`PlayerRef.Together`, tag `AttackedThisTurnByBound`; #10241 kept both
    tags), #10234 (`ForbiddenAct.PayLifeToCastOrActivate` became
    `PayToCastOrActivate`), #10235 (tag `TimesAttackedThisTurn`), #10236
    (`StaticAbility.characteristicDefining`), #10248
    (`LandAllowance.Additional` takes a `Quantity`).
