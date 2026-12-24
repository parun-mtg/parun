# Whether Cultivate puts a land in hand when neither can enter

- **Question**: Cultivate finds two basic land cards ("put one onto the
  battlefield tapped and the other into your hand") with Worms of the Earth
  out. Is either of them "the other"? Write into Being's manifest asks the same
  under Grafdigger's Cage.
- **Rules**: CR 101.3, 608.2d, 701.40f; CR of 2026-11-06.
- **Decision**: No. "The other" is the card left once one is chosen to be put
  onto the battlefield, and none can be (CR 608.2d), as in
  `whether-barrins-spite-returns-a-creature-when-neither-can-be-sacrificed.md`.
  A put that a replacement effect sends elsewhere still names one.
- **Rejected**: Either or both going to hand, which has "the other" name a card
  with no first one.
- **Site**: the `WasBound` condition on the second move in
  `data/cards/cultivate.json` and every card with its wording, and in
  `data/cards/write-into-being.json`. Proved by the scenarios
  `cultivate-puts-neither-land-in-hand-when-worms-of-the-earth-bars-both`,
  `write-into-being-moves-neither-card-when-grafdiggers-cage-bars-the-manifest`
  and
  `flourishing-bloom-kin-takes-the-other-forest-when-containment-priest-exiles-the-first`.
- **Issue**: #15498.
