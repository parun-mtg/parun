# When The Strixhaven-Lorwyn Rover's college is chosen

- **Question**: "Before the game begins, choose a Strixhaven college and a
  Lorwyn creature type". As the deck is built, or at the table once the
  opponents are known?
- **Rules**: CR 103.2c, 607.2p, 903.4, 903.4a, 903.4b (CR of 2026-11-06). No
  ruling.
- **Decision**: As the deck is built, and written in the deck list, for every
  copy and not only a commander. The college gives the card its colour identity,
  which decides what decks may hold it and what its own deck may hold (CR
  903.5c), as CR 903.4b has of a commander's chosen colour.
- **Rejected**: As the game starts: the deck's legality would wait on a choice
  not yet made, and the creature type, chosen in the same sentence, would fit
  itself to the opponents.
- **Site**: `deckOptions` in `data/cards/the-strixhaven-lorwyn-rover.json`, read
  by `Parun.Engine.DeckOption`; `Parun.LegalitySpec`'s "a commander's identity
  is its college's colours, or those of the Nephilim or the colours chosen for
  it".
- **Issue**: #16856.
