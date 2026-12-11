# What range a departed player's effects reach

- **Question**: CR 800.4m keeps a departed player's "until your next turn"
  effects; CR 801.10 limits an effect to its controller's range of influence.
  Under a limited range, what range does a controller who has left the game
  have?
- **Rules**: CR 800.4m, 801.2, 801.2c, 801.10, 807.2a; CR of 2026-11-06.
- **Decision**: The range of the seat they held, for the rest of the turn they
  left, since CR 801.2c fixes who is in each player's range as a turn begins and
  their seat stays counted until the next (as a departed candidate's does,
  `Game.wasInRangeOf`). From the next turn on they hold no seat and their
  effects reach nobody.
- **Rejected**: Nobody from the moment they leave: CR 801.2c's turn-begin
  determination would then not hold for them alone. The seat held until the
  effect ends: CR 801.2c re-counts the seats as each turn begins, and a
  departed player is in none of them.
- **Site**: `Parun.Engine.Game.inRangeSeated`. The scenarios
  `cr-801-2c-a-departed-player-s-ban-reaches-their-range-until-the-next-turn`
  and its control.
- **Issue**: #12159.
