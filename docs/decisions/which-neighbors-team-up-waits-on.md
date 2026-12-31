# Which neighbors Team-Up! waits on

- **Question**: Team-Up! has each player win "if the players to their left and
  right are eliminated". Once a neighbor has left, is the player to that side
  the one who left, or the next still in the game? And is a seat empty before
  Team-Up! resolves a neighbor?
- **Rules**: CR 102.1, 103.1, 104.2b, 611.2c, 800.5; CR of 2026-11-06.
- **Decision**: The nearest player still in the game on each side as Team-Up!
  resolves, fixed for the rest of the game. A second Team-Up! fixes its own.
- **Rejected**: Closing up as seats empty, as "the player to your left" does
  elsewhere ("Whether the player to your left closes up over a seat that
  emptied"): a neighbor would then never be eliminated, and the card would do
  nothing. The seats the game began with: a player whose neighbor left before
  Team-Up! came up would start halfway to winning, and one who had lost both
  would win as it resolved.
- **Site**: `Parun.Engine.Resolve.Arms.Objects.affectPlayers`. The scenarios
  `team-up-waits-on-the-neighbors-still-in-the-game-as-it-resolves` and
  `team-up-has-two-players-win-at-once-when-the-players-between-them-are-gone`.
- **Issue**: none.
