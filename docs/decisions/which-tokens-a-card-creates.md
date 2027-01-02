# Which tokens a card creates

- **Question**: The Brewing Chef takes a card "that creates a token", The Waffle
  Restaurant's deck may hold cards "that can create Food tokens", and The
  Traveling Postman finds a card "that creates a token other than a copy" and
  makes one "of the type of your choice that card can create". Which tokens does
  a card create, asked with no game to look at?
- **Rules**: CR 111.1, 111.3, 707.2, 712.6, 712.6a, 114.3. None of the cards has a ruling.
- **Decision**: Every token an instruction in its text could create, whatever
  "if", "may", mode or player it hangs on: on any of its faces; in an ability it
  grants, or gives an emblem; by a keyword, a keyword action or a cost paid on
  resolution; and in the place of another token or beside it (Peregrin Took).
  The abilities of the token itself don't count (Wolf's Quarry's Boar makes a
  Food, Wolf's Quarry doesn't), nor does what only changes how many tokens there
  are or whose (Doubling Season), nor a rule's own (the head chef's Food). The
  card is read as printed, whatever it has gained or lost in a game. A copy is a
  token, so it is enough for The Brewing Chef, but of no kind a card names: a
  card that only copies creates no Food.
  The Postman picks among all the cards Parun has, at random among those creating
  a token with characteristics of its own. Its own text defines none, so it never
  finds itself. Its controller chooses among the card's different tokens, asked only
  where there are two. One is made, untapped and with nothing else the card does
  to it; a power or toughness the card would work out, such as X, is 0.
- **Rejected**: One face alone, as CR 712.6a reads a card outside the
  battlefield: that rule is about what the card is there, and these cards ask
  what it can do once played. A copy as whatever it might copy: every copier
  would then create Foods. Counting a token's abilities: nearly every chain of
  cards would reach a Food. The size the card would give, read from the
  Postman's game: it stands for a target, a cost or a cast that never was.
- **Site**: `Parun.Engine.TokenMaking.cardTokens`,
  `Parun.Engine.Resolve.Arms.Objects.chosenToken`. Proved by
  `Parun.TokenMakingSpec`, `Parun.LegalitySpec`'s The Waffle Restaurant case and
  the scenarios named `the-brewing-chef-takes-*` and `the-traveling-postman-*`.
- **Issue**: #16854.
