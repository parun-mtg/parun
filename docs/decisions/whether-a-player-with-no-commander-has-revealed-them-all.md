# Whether a player with no commander has revealed them all

- **Question**: Growing Detective and its like ask "if all your commanders have
  been revealed". Does that hold for a player who has no commander, or in a game
  where none was ever secret?
- **Rules**: CR 400.2, 903.3, 903.6; no ruling; CR of 2026-11-06.
- **Decision**: Yes, both. A commander has been revealed unless it is face down
  and secret in the command zone (Command From the Shadows), and the question is
  whether any still is. CR 903.6 puts a commander face up into a public zone, and
  "all" of none holds.
- **Rejected**: Asking for a reveal (CR 701.20a) or a cast to have happened: no
  Detective would work without the one conspiracy. Asking for at least one
  commander: the cards don't say so.
- **Site**: `Parun.Engine.Commander.isSecret`, counted by
  `Parun.Engine.Commander.secretsOf` and proved by the scenarios
  `commander/demon-detective-is-cast-by-a-player-with-no-commander` and
  `commander/command-beacon-reveals-the-secret-commander-it-puts-into-a-hand`.
- **Issue**: #16888.
