# Whether a second Do-It-Yourself Seraph text adds the text boxes again

- **Question**: Do-It-Yourself Seraph "has the text box of each card exiled with
  this creature in addition to its own". It can hold that ability twice: it
  exiled another Do-It-Yourself Seraph, an artifact card. Does it have each
  exiled card's text box once, or once for each ability?
- **Rules**: CR 612.1, 613.1c, 613.8 (CR of 2026-11-06). The rulings on the card
  (2018-01-19) speak of one ability.
- **Decision**: Once. The ability says which text boxes the creature has; the
  second says it over again. Its other abilities are had twice.
- **Rejected**: Once for each. The second ability's text box would itself be
  among those had twice, so the count would never settle.
- **Site**: `Parun.Engine.Projection.View.stampedStaticsOf` and
  `exiledTextBoxes`; proved by
  `data/scenarios/a-do-it-yourself-seraph-with-a-second-one-s-text-has-each-text-box-once.json`.
- **Issue**: #16895.
