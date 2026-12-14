# Whether Cultural Exchange's unequal groups exchange

- **Question**: Cultural Exchange chooses any number of creatures the first
  target player controls, then "the same number" the second controls. When the
  second controls fewer, as many as possible are chosen (CR 609.3). Do the two
  unequal groups still change hands? And if the second controls none?
- **Rules**: CR 701.12a, 701.12b, 609.3; CR of 2026-11-06. Cultural Exchange
  has no rulings.
- **Decision**: Unequal groups exchange: each player gains control of the
  other's chosen creatures, since CR 701.12a voids only an exchange that can't
  be completed and this one can. An empty group exchanges nothing, as no
  creature would come back to its player.
- **Rejected**: Voiding every unequal exchange, which reads "the same number"
  as a condition of the exchange rather than of the choice; CR 701.12a asks
  only whether the exchange can be completed. Giving a whole group away for an
  empty one, which is no exchange at all.
- **Site**: `Parun.Engine.Resolve.Common.exchangeSides`, proved by the
  scenarios
  `cr-701-12a-cultural-exchange-exchanges-unequal-groups-when-the-second-has-fewer-creatures`
  and
  `cr-701-12a-cultural-exchange-exchanges-nothing-when-the-second-player-has-no-creatures`.
- **Issue**: #13025.
