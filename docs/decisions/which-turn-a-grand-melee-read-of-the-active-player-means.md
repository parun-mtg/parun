# Which turn a Grand Melee read of the active player means

- **Question**: CR 102.1's active player is "the player whose turn it is",
  and in Grand Melee several turns run at once (CR 807.4). Which one does a
  question about the active player mean?
- **Rules**: CR 102.1, 500.1, 807.4, 807.4b, 807.5; CR of 2026-11-06.
- **Decision**: Two readings. An anchor read -- who takes the turn's actions,
  APNAP, who gets priority first, "the active player" an effect names, a step
  paired with its player (sorcery timing, an untap step, combat) -- is the
  turn the question arises in, the worked one. A relation read -- "your turn",
  a restriction's or trigger's turn scope -- holds of any running turn, a
  window beside it read off that same turn.
- **Rejected**: The anchor reading for both, under which Gideon Blackblade
  stops being a creature during its controller's own turn whenever another
  turn's question is asked. The relation reading for both, under which Siren's
  Call's "the active player" names two players and sorcery timing pairs one
  turn's step with another's player.
- **Site**: `Parun.Engine.Turn.isActive`, `hasTurnRunning`,
  `duringRunningTurn`, `isFirstTurnOfGame` (an anchor read) and `hasTrait`
  (an extra turn, a relation read: Medomai the Ageless's "during extra
  turns"). `Parun.GrandMeleeSpec`'s "CR 807.4 it is your turn while your
  marker's turn runs", "CR 807.4 Angry Mob counts on its controller's
  running turn" and "CR 807.4 Medomai can't attack while another marker's
  extra turn runs".
- **Issue**: #6117, #11235.
