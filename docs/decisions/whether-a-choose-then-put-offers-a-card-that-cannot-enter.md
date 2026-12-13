# Whether a choose-then-put offers a card that cannot enter

- **Question**: "Choose one of the revealed creature cards and put it onto the
  battlefield" with Grafdigger's Cage out: may the player choose a creature card
  that cannot enter? If so, it stays where it is, not one of "all other cards".
- **Rules**: CR 101.3, 608.2c, 608.2d; CR of 2026-11-06.
- **Decision**: Yes. The choice is of a card of the named kind, and only the
  put is impossible (CR 101.3), as in Thieves' Auction's 2005 ruling
  (`whether-thieves-auction-offers-an-aura-with-nothing-to-enchant.md`). A
  put's own pick ("put a creature card from among them") still offers only
  cards that can enter (CR 608.2d).
- **Rejected**: Reading "and put it" into the choice, so a barred card is not
  offered and every revealed card goes on to the graveyard.
- **Site**: the pick, a `BindObjects` made before the put, in
  `data/cards/dance-pathetic-marionette.json` and
  `data/cards/animal-magnetism.json`, proved by the scenarios
  `dance-pathetic-marionette-leaves-a-chosen-creature-grafdiggers-cage-bars-in-its-library`
  and `animal-magnetism-leaves-a-chosen-creature-grafdiggers-cage-bars-on-top`.
- **Issue**: #12663.
