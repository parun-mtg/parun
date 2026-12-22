# Whether Barrin's Spite returns a creature when neither can be sacrificed

- **Question**: Sigarda, Host of Herons keeps both of Barrin's Spite's targets
  from being sacrificed. Is either of them "the other", returned to its
  owner's hand? Retribution's -1/-1 counter asks the same.
- **Rules**: CR 101.2, 101.3, 608.2d; CR of 2026-11-06.
- **Decision**: No, neither is. "The other" is the creature left once one is
  chosen to be sacrificed. CR 608.2d lets the player choose no impossible
  option, so none is chosen, and CR 101.3 ignores the rest.
- **Rejected**: The player choosing one all the same and the other being
  returned, which has them choose what CR 608.2d forbids. Both being returned,
  "the other" naming one creature.
- **Site**: The second clause of `data/cards/barrins-spite.json` and
  `data/cards/retribution.json`. Proved by
  `data/scenarios/barrins-spite-returns-neither-creature-when-neither-can-be-sacrificed.json`
  and
  `data/scenarios/retribution-shrinks-neither-creature-when-neither-can-be-sacrificed.json`.
- **Issue**: #14260.
