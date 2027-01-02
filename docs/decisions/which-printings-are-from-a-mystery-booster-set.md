# Which printings are from a Mystery Booster set

- **Question**: The Mystery Booster asks for "cards from any Mystery Booster
  set". Which printings are they, when MTGJSON files the cards of the 2019
  boosters, and some of Mystery Booster 2's, under The List (`PLST`)?
- **Rules**: CR 109.3 (CR of 2026-11-06): a printing is no characteristic. No
  rule or ruling says which printings are of a set.
- **Decision**: Those whose set code is `CMB1`, `CMB2`, `MB1`, `MB2` or `MBC`.
  A `PLST` printing is of The List, whatever product it came in, so `MB1`,
  which MTGJSON gives no cards, matches nothing in data/printings.json.
- **Rejected**: A `PLST` printing by its original release date: the same row
  stands for the card of a later List, and the date is not in a game.
- **Site**: The `InSet` filters of `data/cards/the-mystery-booster.json`. Proved
  by `Parun.LegalitySpec`'s "CR 903.5e: The Mystery Booster's deck holds only
  playtest cards, Mystery Booster cards and basic lands, of any colour
  identity".
- **Issue**: #16823.
