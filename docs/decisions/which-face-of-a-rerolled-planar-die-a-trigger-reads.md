# Which face of a rerolled planar die a trigger reads

- **Question**: Monitor Monitor rerolls a blank on the planar die to a blank.
  Does Pompeii ("Whenever you roll a blank on the planar die") scry once or
  twice?
- **Rules**: CR 706.2, 706.2b, 901.3a, 901.8, 901.9a-c; Pippa, Duchess of
  Dice's and Monitor Monitor's rulings; CR of 2026-11-06.
- **Decision**: Once. That a reroll of the planar die is a roll of it is
  forced: Pippa's ruling has a reroll trigger "whenever you roll a die", and
  Monitor Monitor's reaches the planar die, so Stairs to Infinity ("Whenever
  you roll the planar die") draws twice. The face is not: the planar die has
  symbols and blanks, not numbers (CR 901.3a), so CR 706.2's natural result
  names nothing, and a face is read once, off the roll's result after its
  rerolls (CR 706.2, 901.9a-c). CR 901.9's cost counts the special action, not
  the rerolls.
- **Rejected**: Each roll's face read for triggers, as "Which result a
  reroll's trigger reads" reads each reroll's own number for Night Shift of
  the Living Dead. CR 901.8's planeswalking ability is such a trigger, so it
  planeswalks for a Planeswalker symbol rerolled away, against CR 901.9c's
  "If the die roll is the Planeswalker symbol".
- **Site**: `Parun.Engine.Resolve.Effect.throwSettled`'s `recordRerolls`,
  `Parun.Engine.Planechase.roll` and `rollsThisTurn`; the scenarios
  `cr-706-2b-stairs-to-infinity-draws-for-a-reroll-of-the-planar-die` and
  `cr-706-2b-pompeii-scries-once-for-a-blank-rerolled-to-a-blank`.
- **Issue**: none.
