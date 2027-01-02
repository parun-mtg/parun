# What two creature types treated as the same are

- **Question**: The Convincing General says to treat two chosen creature types
  "like they're the same among your creatures and creature cards everywhere".
  What does that do to an object that has one of them?
- **Rules**: CR 109.2, 109.2a, 205.3m, 611.2c, 613.1d, 613.7, 613.8; no ruling;
  CR of 2026-11-06.
- **Decision**: Each creature you control, creature spell you control and
  creature card you own that isn't on the battlefield, Arcane Adaptation's
  reach, has both types while it has either. It is a type-adding effect in
  layer 4 with the timestamp of the start of the game, live for the rest of the
  game: no spell or ability resolves to fix its set (CR 611.2c). An effect it
  depends on applies first (CR 613.8), and a later one that takes a type away
  takes only that type. The two types differ
  (docs/decisions/illusionary-terrains-two-basic-land-types-differ.md).
- **Rejected**: Teaching every test of a subtype that two words are one. An
  effect counting creature types, or making a creature lose one, would then need
  an answer the card doesn't give.
- **Site**: `data/cards/the-convincing-general.json` and
  `Parun.Engine.Resolve.Arms.Damage.modified`, proved by the scenario
  `the-convincing-general-treats-two-types-as-the-same-everywhere`.
- **Issue**: #16849.
