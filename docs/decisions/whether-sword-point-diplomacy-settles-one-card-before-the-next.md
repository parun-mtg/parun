# Whether Sword-Point Diplomacy settles one card before the next

- **Question**: "For each of those cards, put that card into your hand unless any
  opponent pays 3 life." The opponents answer one card at a time. Is each card
  also paid for and moved before the next, or does all of that wait for the last
  answer? It shows with Exquisite Blood, which triggers once for each payment or
  once for all of an opponent's payments together.
- **Rules**: CR 608.2f, 101.4, 118.12a; its ruling of 2017-09-29, "each opponent
  in turn order chooses whether to pay life for one card before proceeding to the
  next card. You choose the order to perform this process for the cards"; CR of
  2026-11-06.
- **Decision**: The whole process is performed for one card, then for the next:
  offered, paid for, and put into the hand or not.
- **Rejected**: Asking card by card and then paying and moving everything at
  once. The ruling speaks only of the choices, but its "perform this process for
  the cards" makes the card the unit, CR 608.2f's third sentence. Reading
  Cleansing the same way: it has no ruling, so CR 101.4's order stands there.
- **Site**: `Parun.Engine.Resolve.Arms.Zones.forEach`, proved by the scenario
  `sword-point-diplomacy-asks-every-opponent-about-one-card-before-the-next`.
- **Issue**: #14994.
