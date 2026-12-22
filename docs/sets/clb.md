# Commander Legends: Battle for Baldur's Gate census

The Commander Legends: Battle for Baldur's Gate (CLB) cards not in the pool
when the run began, and which waited on a capability. Derived 2026-12-22 from
MTGJSON's set list (AllPrintings 5.3.0+20261221) against `origin/main` at
81ba7269e (census #14415, tracker #14414). The set list is
`data/decks/sets/clb/all.txt`, which the suite reads, so every card of the set
stays in the pool.

CLB, released 2022-06-10, has 651 whole card names; no meld cards. The census
counted 350 missing. CANDIDATES leaves out 26 of them (25 Adventures and
Artificer Class), and `parun read` stops at the loyalty of the five missing
planeswalkers, so it read the text of none of the 31.

| Place | Cards |
| --- | --- |
| Census PR (`parun read` accepts) | 57 |
| Batch 1, #14434 (shared new shapes) | 20 |
| Name runs, #14435 to #14447 | 253 (six of 20, seven of 19) |
| Capabilities, #14425 to #14433 (9 issues) | 20 |
| Behind an open issue elsewhere | 0 |
| Keyword-only (ingested) | 0 |

- Trend: the first dry run read 57 of the 350 missing; 20 needed a capability.
- No name run needed a batch-1 shape, so none was blocked.

## Decks

None is committed: decks are optional, so `data/decks/sets/clb/` holds only
the set list, 651 names, each two-faced card by its joined name.

## How it went

Finished 2026-12-22.

| Route | Cards | PRs |
| --- | --- | --- |
| Read (census) | 57 | #14454 |
| Batches | 271 | #14498 (19), #14490 (20), #14486 (20), #14516 (20), #14522 (20), #14524 (20), #14535 (20), #14529 (19), #14530 (19), #14586 (19), #14636 (19), #14667 (18), #14692 (19), #14660 (19) |
| Behind a capability | 22, plus 2 from other sets | below |

- Census trend: the first dry run read 57 of the 350 missing; 20 needed a
  capability. The batches sent two more: Barroom Brawl and Sivriss, Nightmare
  Speaker.
- Capability issues, census order (hardest first), then as filed: #14425 who
  has the initiative, seven cards (#14506); #14426 the players being attacked,
  six cards (#14568); #14427 Volo, Itinerant Scholar (#14496); #14428 Call to
  the Void (#14487); #14429 Raggadragga, Goreguts Boss (#14489); #14430
  Territorial Hellkite (#14497); #14431 Aboleth Spawn (#14484); #14432 Vexing
  Puzzlebox (#14483); #14433 Iron Mastiff (#14722); #14485 Barroom Brawl
  (#14525, which also added Bucknard's Everfull Purse and Hithlain Rope);
  #14666 Sivriss, Nightmare Speaker (#14710).
- Fix issues: #14510 (#14520), #14511 (#14624).
- Filed outside the tracker, still open at the finish: #14757 (Historian's
  Boon), needed by no CLB card.
- Audits: 2 of 11 capability PRs by subagent (#14484, #14568), and the fix PR
  #14624. The other nine capability PRs, the fix PR #14520 and the census were
  reviewed inline; the batches were skipped. Each is recorded on #14414.
  - #14484: an ability that entering creatures triggered together was credited
    to the first alone (#14510), and, older, a watcher that died to
    state-based actions first missed it (#14511).
  - #14568: no defect. No scenario proves the "you" half of Nemesis Phoenix's
    or Undercellar Sweep's attack condition.
  - #14624: no regression; an older defect in a sibling reader (#14757).
- Cost: 988 turns, 193.0M cache read, 6.7M cache write, 1.43M output over the
  28 unit PRs, 886 session-minutes in all. The finish unit's is on its own PR;
  the audit subagents' is not recorded. Wall clock ~6h, from the tracker's
  opening (2026-12-22 15:14 UTC) to the last unit's merge (#14660, 21:15 UTC),
  then the finish.
- `data/legalities.json`: every name of the set already had a row, and the
  finish's `parun ingest`, from MTGJSON of 2026-12-21, changed none. Its
  restamps of `animate-spell`, `lo-and-li-royal-advisors`, `shuriken`,
  `warped-researcher` and `zabaz-the-glimmerwasp` were reverted.
- Owner review:
  - `docs/decisions/` entries: #14483 (the result of a roll of several dice is
    their total), #14496 (types noted for an earlier copy of Volo's Journal),
    #14525 (the opponent to your left passes over a teammate), #14568 (players
    being attacked are not only the attacking player's, which changes Norn's
    Decree under shared team turns).
  - Wire changes to existing cards: #14484 (`CausedByEntry`), #14489
    (`HasAbility`), #14525 (`LeftOf` to `Neighbor`), #14722 (`RollDie.ignore`
    to `keep`).
