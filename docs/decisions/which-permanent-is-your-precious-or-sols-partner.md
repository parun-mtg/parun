# Which permanent is your Precious or Sol's partner

- **Question**: Ormacar, Relic Wraith reads "your Precious" and Sol, Advocate
  Eternal "its partner". Which are they where the deck paired neither card, or
  a commander changed during the game?
- **Rules**: CR 109.5, 702.124e, 903.3; CR of 2026-11-06. MTGJSON lists no
  ruling on it.
- **Decision**: Your other commander: a commander you own that is not the card
  itself, for Ormacar an artifact. Ormacar or Sol need not be a commander too,
  so one from a library finds a commander of that kind. Of two Precious,
  Ormacar reads the greater mana value.
- **Rejected**: The very card paired as the deck was built: nothing but these
  two cards would read a record of the pair, and a commander replaced during
  the game would leave it naming a card that is none.
- **Site**: `data/cards/ormacar-relic-wraith.json` and
  `data/cards/sol-advocate-eternal.json`, proved by the scenarios
  `ormacar-relic-wraith-grows-by-the-mana-value-of-its-precious` and
  `sol-advocate-eternal-attacking-without-its-partner-does-not-trigger`.
- **Issue**: #16850.
