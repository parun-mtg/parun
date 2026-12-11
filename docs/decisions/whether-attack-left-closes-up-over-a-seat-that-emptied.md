# Whether attack left closes up over a seat that emptied

- **Question**: CR 803.1a and 803.1b let a player attack only the opponent seated
  immediately beside them. After a seat empties, is that still measured over it on
  later turns?
- **Rules**: CR 801.2c, 803.1a, 803.1b, 807.2, 807.4h; CR of 2026-11-06.
- **Decision**: Yes, for the rest of the game. A player whose neighbour left can't
  attack again.
- **Rejected**: Closing up as the next turn begins, as range of influence does (CR
  801.2c's Example, 807.4h). The 2026-11-04 audit preferred this: one reading of
  "seat" across a game, and no player locked out by an unrelated concession.
- **Site**: `Parun.Engine.Combat.attackableOpponents`' `Leftward` and `Rightward`
  arms, proved on a later turn by the scenario
  `attack-option-left-seat-empty-on-a-later-turn`; `attack-option-left-seat-empty`
  and `attack-option-right-seat-after-departure` cover the turn the seat empties.
- **Issue**: none.
