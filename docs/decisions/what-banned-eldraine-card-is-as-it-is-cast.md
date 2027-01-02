# What Banned Eldraine Card is as it is cast

- **Question**: Banned Eldraine Card "becomes a copy" of a card its additional
  cost picks, "for the rest of the game in all zones". When, and is the spell
  then announced again as that card?
- **Rules**: CR 400.7, 601.2b, 601.2h, 601.2i, 707.2; the card has no ruling;
  CR of 2026-11-06.
- **Decision**: As the cost is paid. It was announced as Banned Eldraine Card,
  a sorcery costing {1} and the option paid, and nothing is announced again: no
  card of the six has a target or a mode. What becomes cast, and resolves, is
  the card picked, whose copiable values are its own in every zone from then
  on, as a specialized card's are. Mystic Sanctuary resolves onto the
  battlefield as a land nobody played. A cast reversed before it is paid for
  leaves Banned Eldraine Card.
- **Rejected**: Becoming it as the option is announced, before the cost is
  paid, which would price and time the cast by the other card. Becoming it on
  resolution, when a countered one would never have been a copy "in all zones".
- **Site**: `Parun.Engine.Cast.castProposed`, by `CastingCosts.becomesAsPaid`,
  proved by the scenarios
  `banned-eldraine-card-paid-for-with-black-is-cauldron-familiar-in-every-zone`,
  `banned-eldraine-card-paid-for-with-nothing-more-enters-as-mystic-sanctuary-unplayed` and
  `banned-eldraine-card-paid-for-with-red-and-green-resolves-as-escape-to-the-wilds`.
- **Issue**: #16841.
