# Whether a choose-then-put offers a card that cannot enter

- **Question**: "Choose one of the revealed creature cards and put it onto the
  battlefield" with Grafdigger's Cage out: may the player choose a creature card
  that cannot enter? If so, it stays where it is, not one of "all other cards".
- **Rules**: CR 101.3, 608.2c, 608.2d; CR of 2026-11-06.
- **Decision**: Yes. The choice is of a card of the named kind, and only the
  put is impossible (CR 101.3), as in Thieves' Auction's 2005 ruling
  (`whether-thieves-auction-offers-an-aura-with-nothing-to-enchant.md`; that
  card's 2004 ruling refuses it any other card that can't enter). A put's own
  pick ("put a creature card from among them") still offers only cards that can
  enter (CR 608.2d).
- **Rejected**: Reading "and put it" into the choice, so a barred card is not
  offered and every revealed card goes on to the graveyard.
- **Site**: the pick, a `BindObjects` made before the put, in
  `data/cards/dance-pathetic-marionette.json`,
  `data/cards/animal-magnetism.json`, `data/cards/hew-the-entwood.json` and
  `data/cards/boneyard-parley.json` (a pile taken), proved by the scenarios
  `dance-pathetic-marionette-leaves-a-chosen-creature-grafdiggers-cage-bars-in-its-library`,
  `animal-magnetism-leaves-a-chosen-creature-grafdiggers-cage-bars-on-top`,
  `hew-the-entwood-leaves-a-chosen-creature-grafdiggers-cage-bars-on-top` and
  `boneyard-parley-leaves-a-creature-worms-of-the-earth-bars-from-the-taken-pile-in-exile`.
  A put's own pick made in a `BindObjects` says `"act": "PutOntoBattlefield"`:
  `data/cards/turntimber-symbiosis-turntimber-serpentine-wood.json` and
  `data/cards/rootweaver-druid.json`, proved by
  `turntimber-symbiosis-offers-no-creature-card-worms-of-the-earth-bars`; one made in a
  `Search` that names no library is held to it by
  `Parun.Engine.Resolve.Common.mayBePut`, proved by
  `cr-608-2d-swift-warkite-under-grafdiggers-cage-offers-only-the-hand-s-creature`.
- **Issue**: #12663, #15498, #15557, #15681, #15777.
