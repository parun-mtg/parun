# Whether a granted offspring outlives its granter

- **Question**: Zinnia, Valley's Voice says "creature spells you cast gain
  offspring {2} as you cast them", the sentence Ashling, the Limitless uses
  for evoke. Ashling's ruling keeps the evoke when Ashling leaves with the
  spell on the stack. Does the offspring stay when Zinnia does?
- **Rules**: CR 611.3a, 611.3b, 611.3d, 118.8, 118.9, 400.7b, 702.74a,
  702.175a; CR of 2026-11-06. Zinnia's rulings do not say.
- **Decision**: No. CR 611.3d's exception is for "an ability ... that allows it
  to be cast". Evoke's and blitz's alternative cost is one ("you may cast this
  card by paying"); offspring's additional cost is not, so CR 611.3a-b end the
  grant with Zinnia, and offspring's own ruling says no token is made for a
  creature without offspring as it enters, paid or not.
- **Rejected**: Reading "as you cast them" as fixing the grant to the spell
  whatever it grants. CR 611.3a states no such exception for a static ability.
- **Site**: `Parun.Engine.Event.Leave`'s `castForGrant`, proved by the scenario
  `cr-611-3a-zinnia-s-offspring-paid-makes-no-token-once-zinnia-dies`.
- **Issue**: #13985.
