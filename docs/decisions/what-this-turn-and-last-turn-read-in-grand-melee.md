# What "this turn" and "last turn" read in Grand Melee

- **Question**: With several turns running (CR 807.4b), which turn's history
  does "this turn" read, and which turn is "last turn"?
- **Rules**: CR 500.7, 608.2i, 807.2a, 807.4b; CR of 2026-11-06.
- **Decision**: "This turn" reads every running turn's history combined, in
  event order. "Last turn" is the turn that ended most recently.
- **Rejected**: The worked turn alone, which makes a "this turn" static
  ability change as the scheduler moves between turns
  (`Parun.Engine.Engine.runMarkedUnit`). The controller's own turn, which
  most seats are not taking. The turn of the marker whose range covers the
  controller, which CR 807.2a's range of 1 leaves some seats without.
- **Site**: `Parun.Engine.Turn.eventsThisTurn` and its tally siblings, and
  `Parun.Engine.Engine.closeTurn` (`History.pastTurns`).
  `Parun.GrandMeleeSpec`'s "CR 608.2i this turn reads every running Grand
  Melee turn" and "CR 608.2i last turn is the Grand Melee turn that ended
  most recently".
- **Issue**: #6117, #6538.
