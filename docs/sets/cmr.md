# Commander Legends census

The Commander Legends (CMR) cards not in the pool when the run began, and which
waited on a capability. Derived 2026-12-23 from MTGJSON's set list
(AllPrintings 5.3.0+20261221) against `origin/main` at db896db98 (census
#15074, tracker #15073). The set list is `data/decks/sets/cmr/all.txt`, which
the suite reads, so every card of the set stays in the pool.

CMR, released 2020-11-20, has 531 whole card names; no meld cards. The census
counted 155 missing.

| Place | Cards |
| --- | --- |
| Census PR (`parun read` accepts) | 30 |
| Batch 1, #15083 (new and shared shapes) | 20 |
| Name runs, #15084 to #15088 | 97 (two of 20, three of 19) |
| Capabilities, #15076 to #15082 | 8 |
| Behind an open issue elsewhere | 0 |
| Keyword-only (ingested) | 0 |

- Trend: the first dry run read 30 of the 155 missing; 8 needed a capability.
- No name run needed a batch-1 shape, so none was blocked.

## Decks

None was committed: decks are optional, so `data/decks/sets/cmr/` holds only
the set list, 531 names, each two-faced card by its joined name.

## How it went

Finished 2026-12-23.

| Route | Cards | PRs |
| --- | --- | --- |
| Read (census) | 30 | #15089 |
| Batches | 113 | #15124 (20), #15112 (19), #15119 (19), #15120 (19), #15131 (17), #15145 (19) |
| Behind a capability | 12 | below |

- Census trend: the first dry run read 30 of the 155 missing; 8 needed a
  capability. The batches sent four more: Araumi of the Dead Tide, Gilanra,
  Caller of Wirewood, Rebbec, Architect of Ascension and Rootweaver Druid.
- Capability issues, census order (hardest first), then as filed: #15076 Bell
  Borca, Spectral Sergeant (#15121); #15077 Liesa, Shroud of Dusk (#15111);
  #15078 Sengir, the Dark Baron (#15173); #15079 Breeches, Brazen Plunderer and
  Malcolm, Keen-Eyed Navigator (#15109); #15080 Kitesail Skirmisher (#15110);
  #15081 Lathiel, the Bounteous Dawn (#15113); #15082 Azure Fleet Admiral
  (#15156); #15108 Araumi (#15135); #15118 Gilanra (#15151); #15127 Rebbec
  (#15142); #15128 Rootweaver Druid (#15136).
- Fix issues: #15132 (#15140), #15137 (#15146), #15141 (#15149), #15148
  (#15153), #15154 (#15163), #15159 (#15168), #15160 (#15169).
- Filed outside the tracker, still open at the finish: #15177 (Clan Defiance
  under Glarb) and #15182 (a concession in Archenemy Commander), needed by no
  CMR card.
- Audits: 6 of 11 capability PRs by subagent; 3 found rules defects. All six
  batches and 3 of the 7 fix PRs were audited by subagent. The other five
  capability and four fix PRs were reviewed inline; the census was skipped. Each
  is recorded on #15073.
  - #15112: Captain Vargus Wrath's bonus missed noncreature Pirates, and Archon
    of Coronation competed with Enduring Angel (#15132).
  - #15119 and #15120: Gor Muldrak could skip a tied player, as No Witnesses
    already did, and Magus of the Order paid one sacrifice as two (#15137).
  - #15121: Bell Borca's notes depended on order in a mass exile and missed
    cards exiled from outside the game (#15141).
  - #15131: Plague Reaver's return looked only in the graveyard, and Profane
    Transfusion made a token with one target illegal (#15148).
  - #15136: an empty search left the previous player's finds in its slot
    (#15154).
  - #15142: two false offers of X spells (#15159).
  - #15145: a division among "any number" of things could not be declined, as
    in five older cards (#15160).
- Cost: 1064 turns, 199.6M cache read, 5.6M cache write, 1.16M output over the
  25 unit PRs, 912 session-minutes in all. The finish unit's is on its own PR;
  the audit subagents' is recorded only in part, on #15073. Wall clock ~6h, from
  the tracker's opening (2026-12-23 08:52 UTC) to the last unit's merge (#15173,
  14:26 UTC), then the finish.
- `data/legalities.json`: the finish's `parun ingest`, from MTGJSON of
  2026-12-21, added the 155 missing names' rows. Its restamps of
  `animate-spell`, `lo-and-li-royal-advisors`, `shuriken`, `warped-researcher`
  and `zabaz-the-glimmerwasp` were reverted.
- Owner review:
  - `docs/decisions/` entries: #15149
    (`whether-bell-borca-notes-as-a-mass-exile-restores-her-abilities.md`, and
    the conjure entry extended), #15169
    (`whether-stumpsquall-hydra-must-take-a-counter-itself.md`).
  - Wire changes: #15156 (`TurnRole` became `PlayerRole`), #15173
    (`StartingLifeTotal` takes `{"player": ...}`, 25 cards rewritten), #15111
    (`ObjectView.commanderTax`).
