# Whether an exchange of all permanents needs some on each side

- **Question**: Mirror Mirror has two players "exchange control of all
  permanents you and that player control". If one of them controls none, does
  the other still give theirs away?
- **Rules**: CR 701.12a, 701.12b, 701.12d, 701.12f; CR of 2026-11-06. Neither
  Mirror Mirror's nor Everythingamajig's rulings say.
- **Decision**: Yes. What is exchanged is everything each player controls, as
  an exchange of zones takes every card in them, and CR 701.12d and 701.12f
  complete that one with an empty zone.
- **Rejected**: Exchanging nothing, as Cultural Exchange does
  (`whether-cultural-exchanges-unequal-groups-exchange.md`). That card trades
  permanents picked out one for another, so an empty group leaves nothing to
  trade for.
- **Site**: `Parun.Engine.Resolve.Common.exchangeSides`, proved by the scenario
  `mirror-mirror-gives-everything-to-a-player-with-nothing`.
- **Issue**: #16914.
