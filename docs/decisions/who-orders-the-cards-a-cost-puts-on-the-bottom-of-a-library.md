# Who orders the cards a cost puts on the bottom of a library

- **Question**: Gurzigost's upkeep cost puts two cards from your graveyard on
  the bottom of your library. CR 401.4 lets the owner arrange cards that an
  effect puts in one position, but a cost is no effect. In what order do they
  go?
- **Rules**: CR 401.4, 118.12, 118.12a; Library of Leng's ruling of 2004-10-04
  ("costs aren't effects"); Gurzigost's rulings don't say; CR of 2026-11-06.
- **Decision**: CR 401.4's order: the owner, whether or not the payer, arranges
  them.
- **Rejected**: an order the engine fixes, such as the graveyard's or the
  choosing order: no rule picks one, so it would make the player's choice.
- **Site**: `Parun.Engine.Cost`'s `payPayable` arm for
  `MoveCardsFromGraveyard`, proved by the scenario
  `gurzigost-puts-two-graveyard-cards-on-the-bottom-of-your-library-to-stay`,
  and for an owner who is not the payer by
  `jotun-grunt-puts-two-cards-from-each-of-two-graveyards-on-the-bottom-for-two-age-counters`.
- **Issue**: #5472.
