# Dissension census

The Dissension (DIS) cards not yet in the pool, and which wait on a
capability. Derived 2026-12-11 from MTGJSON's set list (AllPrintings
5.3.0+20261210) against `data/cards/` at aebb28ea (census #12145, tracker
#12144). The set list is `data/decks/sets/dis/all.txt`, which the suite
reads, so every card of the set stays in the pool.

DIS has 180 whole card names from 190 printings (170 `normal`, 20 `split`);
the set list holds the 180, each split card by MTGJSON's joined name. The
census counted 142 missing (38 already in the pool).

| Place | Cards |
| --- | --- |
| Translated (census PR) | 26 |
| Batches #12153 through #12158 | 112 |
| Capability issues #12149 through #12152 | 4 (4 issues) |

- Trend: the first dry run translated 34, 26 of them missing cards (8 were
  already in the pool); 4 cards (4 issues) needed a capability.
- No missing DIS card's whole text is keywords.
- Batch 1 (#12153) took the 11 cards sharing two shapes no pool card writes:
  "sacrifice it unless {C} was spent to cast it" (six) and the Eidolons'
  multicolored-spell return from the graveyard (five). The rest are name
  runs of 20 or 21. Graft, forecast, hellbent, the bounce lands, hybrid mana
  and the split cards each had a pool sibling.

## Decks

None is committed: decks are optional, so `data/decks/sets/dis/` holds only
the set list, 180 names.

## How it went

Finished 2026-12-11.

| Route | Cards | PRs |
| --- | --- | --- |
| Translated (census) | 26 | #12162 |
| Batches | 110 | #12171 (11), #12189 (20), #12185 (20), #12184 (20), #12176 (19), #12178 (20) |
| Behind a capability | 6 | below |

- Census trend: the first dry run translated 34 names, 26 of the 142
  missing; 4 needed a capability. Batches overturned two more verdicts:
  Psychic Possession (#12175) and Weight of Spires (#12177), each a
  capability issue filed from a batch.
- Capability issues, hardest first: #12149 War's Toll (#12168), #12150
  Protean Hulk (#12169), #12151 Magewright's Stone (#12172), #12152 Street
  Savvy (#12166), #12175 Psychic Possession (#12186), #12177 Weight of
  Spires (#12188).
- Filed along the way: #12175 and #12177 (batch verdicts, above), #12181,
  #12182, #12183 and #12194 (audit fixes, below).
- Fix issues: #12181 a total-capped search was answered in one go, the
  engine trimming a repeated over-total answer (#12190); #12182 on a shared
  team turn one teammate's attack required the other's creatures (#12187);
  #12183 a creature kept home by an attack cost counted as required, with no
  decision entry (#12192); #12194 the settled count in `Requirement.boosted`
  could offer a creature no declaration can hold (#12197).
- Audits: 6 of 12 PRs that changed engine code, by Opus subagent; 3 found
  rules defects. Reviewed inline: #12176, #12178, #12186, #12187, #12188 and
  #12197. Skipped the census and five batches (card data, scenarios, a
  lint-spec row or an additive renderer alternative). Each is recorded on
  #12144.
  - #12168: a shared team turn made one teammate's attack require the
    other's creatures (filed #12182); a creature kept home by an attack cost
    was counted as required, with no `docs/decisions/` entry (filed #12183).
  - #12169: the engine trimmed a repeated over-total answer greedily while
    the bot answered with a random subset, and unprinted `Search.total`
    shapes were unfenced (filed #12181).
  - #12192 (fix of #12183): `Requirement.boosted` could accept a witness
    lacking the forced creature (filed #12194).
  - #12166, #12172, #12190: no rules defect.
- Cost: 238.6M cache read over the 17 unit PRs the tracker records; 1841
  turns over 16 of them (#12190's not recorded); 482 session-minutes in
  all. Cache write, output and the audit subagents' are not recorded on the
  tracker. The finish unit's is on its own PR. Wall clock: the tracker's
  opening time is not recorded; the last unit merged (#12197) at 2026-12-11
  12:41 UTC.
- `data/legalities.json`: the finish's `parun ingest` changed nothing; every
  DIS name already had a row.
- Owner review:
  - `docs/decisions/`: #12192 added
    `docs/decisions/a-quiet-wars-toll-obeys-what-an-attack-could.md`.
  - Findings of the #12190 audit, not filed, neither reached by a DIS card:
    a repeated refused answer to an uncapped search is taken as it stands
    (`Damage.search`'s `ask`, the CR 603.3d shape), and
    `UntapRestriction.settle` fills past a short answer by design (CR
    502.3).
