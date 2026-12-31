# Whether Mad Labs' choosers are told what they choose for

- **Question**: Mad Labs has three players choose a permanent type, a number and
  a keyword counter, and says "don't reveal the second ability before the words
  have been chosen!" Does the game keep that ability from them, or limit what
  they may choose by what it will do?
- **Rules**: CR 101.4b, 400.2, 608.2d; CR of 2026-11-06. The card has no ruling.
- **Decision**: Nothing is hidden: the card is face up in the command zone, a
  public zone. Each prompt names only the kind of thing being chosen, and no
  choice is refused for what the second ability would do with it: a type no
  permanent has is legal, and so is a counter no permanent could get.
- **Rejected**: Masking the card's text until the third choice, which no rule
  lets a face-up card do and which a player who knows the card sees through.
  Dropping options the second ability could not use, reading CR 608.2d's
  "impossible" over it: that would tell the chooser what the choice is for.
- **Site**: `Parun.Engine.Resolve.Arms.Counters.chooseCounterKind` and
  `data/cards/mad-labs.json`, proved by the scenario
  `mad-labs-at-two-seats-comes-back-around-and-copies-nothing-where-no-permanent-has-the-type`.
- **Issue**: #16511.
