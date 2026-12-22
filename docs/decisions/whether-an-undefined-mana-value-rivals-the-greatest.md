# Whether an undefined mana value rivals the greatest

- **Question**: Cait, Cage Brawler gets counters "if you discarded the card
  with the greatest mana value among those cards or tied for greatest". The
  defending player's Library of Leng puts their discard on top of their
  library unrevealed: is yours still the greatest?
- **Rules**: CR 701.9c, 202.3; Cait's and Library of Leng's rulings (none on
  the case, searched 2026-12-22); CR of 2026-11-06.
- **Decision**: Forced: the hidden card's mana value is undefined (CR 701.9c),
  so its own discarder has not discarded the greatest. Not forced: an
  undefined value is left out of the comparison, so the greatest is found
  among the cards that have one, and yours, alone, is it.
- **Rejected**: No greatest at all while one value is undefined, so no
  counters: it lets an undefined value answer the comparison, where every
  other reader of a discard passes the card over (Psychic Miasma's "if a land
  card is discarded this way"). Reading the hidden card's printed mana value:
  CR 701.9c forbids it.
- **Site**: `Parun.Engine.Resolve.Arms.Counters.bindLeaders`, through
  `Parun.Engine.Count.findableAfterMove`. Proved by `data/scenarios`'
  `cait-cage-brawler-gets-nothing-for-a-discard-library-of-leng-hid` and
  `cait-cage-brawler-grows-over-a-discard-the-defending-player-s-library-of-leng-hid`.
- **Issue**: #14318.
