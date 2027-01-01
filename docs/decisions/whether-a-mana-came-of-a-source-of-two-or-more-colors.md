# Whether a mana came of a source of two or more colors

- **Question**: {Z} is "one mana from any source that could add two or more
  colors of mana" (Gigi Wellplayed). When is the source asked, and what of a
  source that is a spell, or is gone?
- **Rules**: CR 105.2c, 106.3, 106.7, 608.2h; CR of 2026-11-06, which has no
  {Z}. CR 106.7 says what a permanent could produce, replacements included. No
  ruling on any card with {Z}.
- **Decision**: As it makes the mana, by CR 106.7's reading, for whoever adds
  it: an Exotic Orchard counts while the opponents' lands give it two colors,
  and a Taiga under Contamination doesn't. Colorless is no color. A spell is
  asked what its own instructions could add, all of its chosen modes together,
  and a source now gone what it could as it left, or what the instruction adding
  the mana offers.
- **Rejected**: Asking as the mana is spent: the source may be gone by then, and
  {S} reads its source as the mana is made. Reading the card's printed
  abilities: "could add" is CR 106.7's "could produce". Permanents only, since
  CR 106.3 makes a spell the source of its mana.
- **Site**: `Parun.Engine.Production.productionTagsGiven` and `typesAdding`,
  proved by the `experiment-five-s-z-*` scenarios in
  `data/scenarios/mana-symbol/`.
- **Issue**: #16826.
