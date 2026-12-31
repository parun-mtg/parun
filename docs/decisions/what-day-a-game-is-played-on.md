# What day a game is played on

- **Question**: Hosting Season does one thing "while it's October 25th, 2024",
  another on the two days after, and both "on any other date". What date does
  a game have?
- **Rules**: None. The CR never mentions a date, and Scryfall lists no
  rulings; CR of 2026-11-06.
- **Decision**: One other than those three, always: they have passed, so both
  abilities apply in every game.
- **Rejected**: The date the game is played on, from a clock: the engine is
  pure (`docs/design.md` section 2.1), and a replay would answer differently.
  A pregame setting: no game started now could truthfully choose one of the
  three.
- **Site**: `data/cards/hosting-season.json`, proved by the scenario
  `hosting-season-copies-your-commander-twice-with-a-counter-each`.
- **Issue**: #16710.
