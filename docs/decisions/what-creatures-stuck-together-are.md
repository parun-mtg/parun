# What creatures stuck together are

- **Question**: S.N.O.T. "may enter stuck to another creature named S.N.O.T.",
  and they "form a single creature". Does it enter, whose is the creature, and
  which cards count as named S.N.O.T.?
- **Rules**: None: the CR has no sticking together, and the card has no
  ruling. CR 731.2, merging, is the nearest shape (CR of 2026-11-06).
- **Decision**: A merge (CR 731.2b): the arriving card becomes part of the
  creature already there and enters nowhere. That creature keeps its
  controller, its counters, what is attached to it, its tapped state and its
  values. It may be any player's, and each card goes to its own owner's zone
  once it leaves. The count is of the cards and tokens whose printed name is
  S.N.O.T., so a Clone that is a copy of one may stick but adds nothing; a
  creature made of one card counts 1, a Clone of S.N.O.T. included.
- **Rejected**: Entering and then merging, since one permanent would be two for
  a moment that triggers see. Counting a stuck Clone: it is a card named Clone
  once it is no permanent of its own. Each card's text on the creature, as
  mutate has it: a copy of the creature would ask to stick once for each.
- **Site**: `Parun.Engine.Event.Merge.stick` and
  `Parun.Types.Quantity.ComponentsNamed`, proved by data/scenarios/snot.
- **Issue**: #16913.
