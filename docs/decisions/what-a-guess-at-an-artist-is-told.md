# What a guess at an artist is told

- **Question**: Squirrel Farm reveals a card "covering the artist credit" and an
  opponent guesses the artist. What are they shown, and when is a guess right
  for a card of several artists or none?
- **Rules**: CR 701.20a (CR of 2026-11-06): a revealed card is shown to all
  players. CR 109.3: an artist is no characteristic. The card has no ruling.
- **Decision**: Every player is told the card's characteristics, its name among
  them, and not its set or collector number. Any one of its artists is right.
  With none, a card of no printing among them, every guess is wrong.
- **Rejected**: Showing the printing: a player holding a card with the credit
  covered sees the set, but a client turns a set and number into the credit
  itself. Wanting every artist named: the card asks for one.
- **Site**: `Parun.Engine.Resolve.Arms.Zones.guess`. Proved by
  `Parun.PrintingSpec`'s "a card Squirrel Farm reveals with its credit covered
  is known by its name, not by its printing" and the scenario
  `squirrel-farm-makes-a-squirrel-only-when-the-artist-is-guessed-wrong`.
- **Issue**: #16846.
