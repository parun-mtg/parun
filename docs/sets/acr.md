# Assassin's Creed census

AllPrintings 5.3.0+20261223 against `origin/main` c11cab2a4: 138 ACR names, 100 missing (whole names; no meld cards).

| Place | Cards |
| --- | --- |
| Census PR (`parun read` accepts) | 24 |
| Batch 1, #15468 (new and shared shapes) | 23 |
| Name runs, #15469, #15470 and #15471 | 51 (17 each) |
| Capabilities, #15466 and #15467 | 2 |
| Behind an open issue elsewhere | 0 |
| Keyword-only (ingested) | 0 |

- Capabilities, hardest first: #15466 Adrestia; #15467 Become Anonymous.
- No run needs a batch-1 shape, so no run is blocked by it.
- "Historic" is missing from the Oracle grammar and stops 14 of the cards, all in batch 1, which adds the word first.
- Five of the missing are Sagas, for which `parun read` has no candidate: Ballad of the Black Flag and Origin of the Hidden Ones (#15468); Fall of the First Civilization (#15470); The Aesir Escape Valhalla and The Revelations of Ezio (#15471).
- The batch verdicts are by reading, with no card written. The likeliest to turn into capabilities: Altaïr Ibn-La'Ahad and Ratonhnhaké꞉ton (#15468), Apple of Eden, Isu Relic, Brotherhood Headquarters and Caduceus, Staff of Hermes (#15469), Senu, Keen-Eyed Protector and Sokrates, Athenian Teacher (#15471).
- Trend: the first dry run read 24 of the 100 missing; 2 need a capability.

## How it went

Finished 2026-12-24.

| Route | Cards | PRs |
| --- | --- | --- |
| Read (census) | 24 | #15472 |
| Batches | 73 | #15683 (17), #15684 (17), #15685 (16), #15699 (23) |
| Behind a capability | 3, plus 0 from other sets | below |

- Census trend: the first dry run read 24 of the 100 missing; 2 needed a
  capability. A batch overturned one verdict: Monastery Raid left #15470.
- Capability issues, hardest first, then as filed: #15466 Adrestia (#15479),
  #15467 Become Anonymous (#15481), #15480 Monastery Raid (#15693).
- Filed along the way: #15480 (a lint omitted freerunning costs), #15698,
  #15706 and #15710 (audit findings and weak scenarios). All closed.
- Known defects, each described by an issue outside the set:
  - Fall of the First Civilization had you draw first even on an opponent's
    turn (#15576); closed since, so no longer a defect.
  - Bleeding Effect passed on only plain trample (#15580); closed by #15708,
    so no longer a defect.
- Audits: 4 subagent audits, all of batch PRs; the 3 capability PRs and the 3
  fix PRs reviewed inline; the census skipped. All 4 found rules defects.
  - #15683: a copied Apple of Eden made an owner draw twice (#15698, fixed by
    #15700).
  - #15684: Sigurd triggered once for several lore counters put at once
    (#15698, fixed by #15700).
  - #15685: Loyal Inventor counted Assassins before its search (#15706, fixed
    by #15713).
  - #15699: Ratonhnhaké꞉ton's triggers each offered every token made, and
    Altaïr's end-of-combat exile waited for your own turn (#15710, fixed by
    #15716).
- Cost: 498 turns, 93.7M cache read, 2.34M cache write, 572k output over the
  11 unit PRs, each of which recorded one, 612 session-minutes in all. The
  finish unit's is on its own PR. Wall clock ~5h, from the tracker's opening
  to the last unit's merge (#15716), then the finish.
- Owner review:
  - Wire additions, no pool card rewritten: #15479
    (`EventShape.TappedToPay`), #15481 (`Cloak` gains `tapped`).
  - #15699 added "historic" to the Oracle grammar and renderer.
