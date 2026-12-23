# Commander Masters census

The Commander Masters (CMM) cards not in the pool when the run began, and which
waited on a capability. Derived 2026-12-23 from MTGJSON's set list
(AllPrintings 5.3.0+20261221) against `origin/main` at 819dd401f (census
#15190, tracker #15189). The set list is `data/decks/sets/cmm/all.txt`, which
the suite reads, so every card of the set stays in the pool.

CMM, released 2023-08-04, has 737 whole card names; no meld cards. The census
counted 85 missing.

| Place | Cards |
| --- | --- |
| Census PR (`parun read` accepts) | 7 |
| Batch 1, #15205 (new and shared shapes) | 21 |
| Name runs, #15206 to #15208 | 51 (17 each) |
| Capabilities, #15199 to #15204 | 6 |
| Behind an open issue elsewhere | 0 |
| Keyword-only (ingested) | 0 |

- Trend: the first dry run read 7 of the 85 missing; 6 needed a capability.
- No name run needed a batch-1 shape, so none was blocked.

## Decks

None was committed: decks are optional, so `data/decks/sets/cmm/` holds only
the set list, 737 names.

## How it went

Finished 2026-12-23.

| Route | Cards | PRs |
| --- | --- | --- |
| Read (census) | 7 | #15209 |
| Batches | 72 | #15291 (21), #15288 (17), #15292 (17), #15297 (17) |
| Behind a capability | 6, plus 1 from another set | below |

- Census trend: the first dry run read 7 of the 85 missing; 6 needed a
  capability. The batches sent none more.
- Capability issues, census order (hardest first): #15199 Teyo, Geometric
  Tactician (#15277); #15200 Mirri, Weatherlight Duelist (#15306); #15201 Sower
  of Discord (#15270); #15202 Sliver Gravemother, and Graywater's Fixer of OTC
  (#15273); #15203 Custodi Squire (#15275); #15204 Onakke Oathkeeper (#15269).
- Fix issues: #15303 (#15318), #15308 (#15310), #15311 (#15313), #15312
  (#15314), #15329 (#15332), #15336 (#15337).
- Filed along the way outside the tracker: none recorded.
- Audits: 2 of 6 capability PRs by subagent; neither found a wrong play in the
  card's own behaviour. All four batches and 2 of the 6 fix PRs were audited by
  subagent. The other four capability and four fix PRs were reviewed inline;
  the census was skipped. Each is recorded on #15189.
  - #15277: a `docs/decisions/` entry's reason contradicted CR 607.1c (#15303,
    whose fix found a range-of-influence bug).
  - #15291: Yennett judged the half being cast, not the revealed card (#15308).
  - #15288 and #15292: no card defect; scenarios that proved too little, and
    Guff's casts shared one event (#15308, #15312).
  - #15297: Rukarumel missed a creature card you own while another player casts
    it, as six older cards did (#15311).
  - #15318: under a limited range, the walk to a neighbor could name the player
    on the other side (#15329).
  - #15332: a planar card's choice was cut to range, and prose overstated
    (#15336).
- Cost: 578 turns, 92.0M cache read, 3.27M cache write, 0.66M output over the
  17 unit PRs, 638 session-minutes in all. The finish unit's is on its own PR;
  the audit subagents' is not recorded. Wall clock ~8h, from the tracker's
  opening (2026-12-23 15:04 UTC) to the last unit's merge (#15337, 22:43 UTC),
  then the finish.
- `data/legalities.json`: the finish's `parun ingest`, from MTGJSON of
  2026-12-23, added the 85 missing names' rows and Graywater's Fixer's. Its
  restamps of `animate-spell`, `lo-and-li-royal-advisors`, `shuriken`,
  `warped-researcher` and `zabaz-the-glimmerwasp` were reverted.
- Owner review:
  - `docs/decisions/` entries: #15277 added one on Teyo's second choice, which
    #15318 replaced with `whether-teyo-leaves-battles-open-to-attack.md`; #15332
    added `whether-a-neighbor-out-of-range-is-passed-over.md`.
  - Wire changes: #15270 (`ChooseAnotherPlayer`, choice ordinals), #15273
    (encore carries a price), #15269 (attack-cost scope is a set of target
    kinds, 32 cards respelled), #15277 (`CantAttackWithCreatures` takes a
    value), #15275 (`VoteObjects.graveyards`), #15306
    (`ForbiddenAct.BlockWithMoreThan`).
