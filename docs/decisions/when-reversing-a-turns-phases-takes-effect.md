# When reversing a turn's phases takes effect

- **Question**: Topsy Turvy reverses "the phases of each player's turn". If it
  enters or leaves the battlefield partway through a turn, does the rest of
  that turn change order?
- **Rules**: CR 500.1, 505.1a, 611.3a; Topsy Turvy's rulings say only that
  steps keep their order and that an even number cancel out. CR of 2026-11-06.
- **Decision**: No. A turn's phase order is fixed as it begins; a Topsy Turvy
  arriving or leaving mid-turn changes the next turn.
- **Rejected**: Reordering what is left of the turn, as CR 611.3a's effect
  applying at every moment might suggest: a turn half taken has no place in
  the reversed order to rejoin, and reordering it could repeat a phase already
  taken or skip one still owed, which no phase-adding or skipping rule
  describes.
- **Site**: `Parun.Engine.Engine.newTurn`, proved by the scenario
  `topsy-turvy-reverses-the-phases-of-the-next-turn`.
- **Issue**: #5743.
