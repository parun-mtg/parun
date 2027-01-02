# Which printing a deck list's bare name brings

- **Question**: CR 718.1 lets two printings of one Attraction light different
  numbers. A deck list line naming only the card says which card, not which
  printing. Which lights does it bring? And which rarity, set and marks, for a
  card that asks (Well Done)?
- **Rules**: CR 718.1, 718.2 (CR of 2026-11-06); nothing official reads deck
  lists.
- **Decision**: The card's first printing in data/printings.json, by set code
  then collector number, which settles its rarity, set, marks and artist too. A
  `(SET) NUMBER` suffix names one exactly, and so chooses others.
- **Rejected**: No lights, which brings an Attraction no roll ever visits;
  the most recent or cheapest printing, which the table cannot order without
  more data and which a new set would silently change.
- **Site**: `Parun.DeckList.printingOf`, through `firstPrintings`. Proved by
  `Parun.DeckListSpec`'s "CR 718.1 a bare name is the card's first printing".
- **Issue**: #4118, #16822.
