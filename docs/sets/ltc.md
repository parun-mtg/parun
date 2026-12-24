# Tales of Middle-earth Commander census

AllPrintings 5.3.0+20261223 against `origin/main` 147430832: 341 LTC names, 84 missing (whole names; no meld cards).

| Place | Cards |
| --- | --- |
| Census PR (`parun read` accepts) | 12 |
| Batch 1, #15359 (new and shared shapes) | 23 |
| Name runs, #15360 and #15361 | 44 (22 each) |
| Capabilities, #15355 to #15358 | 5 |
| Behind an open issue elsewhere | 0 |
| Keyword-only (ingested) | 0 |

- Capabilities, hardest first: #15355 Erestor of the Council and Model of Unity; #15356 Fealty to the Realm; #15357 Gollum, Obsessed Stalker; #15358 Call for Aid.
- Cards of other sets the same shapes would serve: Grudge Keeper (CNS) with #15355.
- No run needs a batch-1 shape, so no run is blocked by it.
- Four of the missing are Sagas, for which `parun read` has no candidate: In the Darkness Bind Them (#15360); Oath of Eorl, Of Herbs and Stewed Rabbit and Song of Eärendil (#15361).
- The batch verdicts are by reading, with no card written. The likeliest to turn into capabilities: Gandalf of the Secret Fire and Lord of the Nazgûl (#15359), Gilraen, Dúnedain Protector (#15360), Olórin's Searing Light, Summons of Saruman and Visions of Glory (#15361).
- Trend: the first dry run read 12 of the 84 missing; 5 need a capability.

## How it went

Finished 2026-12-24.

| Route | Cards | PRs |
| --- | --- | --- |
| Read (census) | 12 | #15362 |
| Batches | 64 | #15388, #15387, #15385 |
| Behind a capability | 8, plus 0 from other sets | below |

- Census trend: the first dry run read 12 of the 84 missing; 5 needed a
  capability, and the batches found 3 more.
- Capability issues, hardest first: #15355 Erestor of the Council and Model of
  Unity (#15384), #15356 Fealty to the Realm (#15383), #15357 Gollum, Obsessed
  Stalker (#15380), #15358 Call for Aid (#15379). Filed by the batches: #15377
  Rampaging War Mammoth (#15393), #15378 Rohirrim Chargers (#15398), #15382
  Frodo, Adventurous Hobbit (#15397, no engine change).
- Filed along the way: #15391 (an extra vote with nothing to vote for, #15401),
  #15392 (three cards each missing a clause, #15403), #15395 (Lobelia's late
  exiles, #15406), #15396 (the Frying Pan offered a Food, #15414), #15399 (Crown
  of Gondor and Lord of the Nazgûl, #15410), #15400 (weak scenarios, #15404),
  #15418 (an attachment to a token never made, #15419).
- Audits: 2 of 7 capability PRs (the other 5 reviewed inline), all 3 batch PRs,
  and two fix PRs together.
  - #15384: an optional extra vote offered with nothing to vote for, #15391.
  - #15383: no rules defect; a proof gap, #15400.
  - #15385: three card defects, #15392; weak scenarios, #15400.
  - #15387: two defects, #15395 and #15396; weak scenarios, #15400.
  - #15388: two card defects and weak scenarios, #15399.
  - #15406 and #15414: no wrong play; an offer with no token and a lost proving
    scenario, #15418.
- Cost: the PRs' `Cost:` lines summed (#15362, #15379, #15380, #15383, #15384,
  #15385, #15387, #15388, #15393, #15397, #15398, #15401, #15403, #15404,
  #15406, #15410, #15414, #15419): 618 turns, 105.7M cache read, 3.58M cache
  write, 729k output. The audit subagents' cost: not recorded. Wall clock
  ~4h30m, from the tracker's opening (00:18 UTC) to the last merge before the
  finish (#15419, 04:49 UTC).
- Owner review:
  - #15384: `docs/decisions/whether-players-finish-voting-when-every-voter-abstains.md`;
    `VotesRevealed` widened into `VoteFinished`.
  - #15403: `docs/decisions/whether-tempt-with-discoverys-repeated-lands-enter-together.md`.
  - #15383 and #15380: an optional payload on `SetControllerToSource` and a
    window on `DealtDamageThisTurn`.
