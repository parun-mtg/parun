# What The Trivia Mastermind may ask of a card

- **Question**: Its controller chooses "a category among power, toughness, or
  mana value", and an opponent guesses. May they ask the power of a card with
  none, and what may the opponent answer?
- **Rules**: CR 107.1, 202.3, 208.1, 608.2d, 609.3; CR of 2026-11-06. No ruling.
- **Decision**: Only a category the card has a number in. A land is asked its mana
  value, 0, and nothing is chosen. The opponent, of the controller's choice, is
  told the card's name and answers any whole number, with no range and no word on
  whether the card has such a number. Where all three cards are playtest cards
  none is chosen or guessed at, and each goes to the bottom.
- **Rejected**: The power of a land, which no answer matches: the controller would
  always win the card.
- **Site**: `Parun.Engine.Resolve.Arms.Zones.guess`; the scenarios
  `the-trivia-mastermind-*`.
- **Issue**: #16925.
