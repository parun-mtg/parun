# Which result a reroll's trigger reads

- **Question**: A reroll is a roll of its own (Pippa, Duchess of Dice's ruling),
  so Farideh, Devil's Chosen triggers for it. Is "those results" the number the
  reroll came up, or the die's final result once CR 706.2b's later adjustments
  (Night Shift of the Living Dead) apply to the original roll?
- **Rules**: CR 706.2, 706.2b, 603.2; Grave Endeavor's ruling of 2021-07-23
  reads a "result" after modifications, without saying which roll a modifier
  after a reroll modifies; Farideh has no ruling, and Night Shift of the
  Living Dead's and Wall of Fortune's don't reach it. A trigger on one die's
  result ("whenever you roll a 6") is no part of this: Resolute Veggiesaur's
  ruling of 2022-10-07 has a rerolled die count as a single roll, its last. CR
  of 2026-11-06.
- **Decision**: The number the reroll came up. A later reroll of the die, like
  an adjustment, modifies the original roll, whose own trigger reads the final
  result.
- **Rejected**: The final result, or the number after later rerolls of the die
  (two Walls of Fortune): either gives the reroll's event a number from a
  modifier applied after that event, to a roll it is not part of.
- **Site**: `Parun.Engine.Resolve.Effect.throwSettled`'s `rethrow` and
  `recordRerolls`, proved by the scenario
  `farideh-devil-s-chosen-reads-a-reroll-s-own-result-not-a-later-reroll-s`.
- **Issue**: #16725, the ruling contradicting that such a reroll is a roll
  beside the one it replaced.
