# Which cards "a Tomik card" and "Tiro" mean for a second commander

- **Question**: Ral, Smitten with Order lets "a Tomik card" also be your
  commander, and gives a creature double strike if it "is Tomik". Tomik is no
  subtype. King Kynaios of Meletis can be your commander "alongside Tiro", and
  a card named Kynaios and Tiro of Meletis exists too. Which cards are these,
  and is a card whose back face alone is a Chandra "a Chandra card"?
- **Rules**: CR 201.2, 201.5c, 205.3j, 712.6a, 903.3; CR of 2026-11-06. MTGJSON
  lists no ruling for any of the cards.
- **Decision**: Where the word is a planeswalker type, a card with that subtype
  on its front face, as "a Jace card" is for behold. Where it is not, a card
  named for that one character: the five printed Tomiks for "a Tomik card", and
  King Tiro of Meletis for "Tiro", whose own ability names Kynaios back.
- **Rejected**: Every card with the word in its name, which takes in Chandra's
  Phoenix and Kynaios and Tiro of Meletis, a card of two characters. Only Tomik,
  Devoted to Chaos for "a Tomik card": "a" speaks of a class.
- **Site**: `deckRules` in `data/cards/ral-smitten-with-order.json` and the
  seven cards like it, read by `Parun.Engine.Commander.Designation.admitsBeside`, proved by
  the scenarios
  `ral-smitten-with-order-lets-another-tomik-card-be-a-second-commander` and
  `ral-smitten-with-order-gives-any-tomik-double-strike`.
- **Issue**: #16648.
