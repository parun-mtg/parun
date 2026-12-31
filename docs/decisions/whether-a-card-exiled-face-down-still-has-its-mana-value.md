# Whether a card exiled face down still has its mana value

- **Question**: Thought-String Analyst exiles the top card of an opponent's
  library face down, then "you lose life equal to its mana value". How much?
- **Rules**: CR 202.3a, 406.3a, 608.2h; CR of 2026-11-06. Scryfall lists no
  rulings for the card, which is digital-only.
- **Decision**: The mana value the card had in the library, before the move. The
  instruction asks about the one card it has just moved, and that is what it
  was when last it had characteristics.
- **Rejected**: 0, on CR 406.3a's "no characteristics": the clause would then
  never do anything, on any board.
- **Site**: `Parun.Oracle.Syntax.Count.unveiling`, which writes the number as
  `BoundReading.BeforeMove`'s, proved by the scenario
  `thought-string-analyst-exiles-a-card-face-down-loses-its-mana-value-and-plays-it-for-any-mana`.
- **Issue**: #16685.
