# Who orders Zevlor's copies

- **Question**: Zevlor, Elturel Exile copies a spell "for each other
  opponent". With two or more such opponents, do the copies go on the stack in
  turn order, or in an order Zevlor's controller chooses? The last one put on
  resolves first.
- **Rules**: CR 405.3, 608.2f, 707.10d, 707.10e; CR of 2026-11-06. Neither
  CR 707.10e nor Zevlor's rulings of 2022-06-10 mention the order.
- **Decision**: The controller chooses, across opponents. One instruction makes
  all the copies and one player controls them, which is CR 405.3's case.
- **Rejected**: CR 608.2f's APNAP order. It covers an action that "can't be
  processed simultaneously", and CR 405.3 has several objects go on the stack
  at the same time. CR 707.10d gives the choice for the like "copy it for each"
  wording too.
- **Site**: `Parun.Types.LoopOrder.ByController`, read by
  `Parun.Engine.Resolve.Arms.Zones.forEach`, proved by the scenario
  `cr-405-3-zevlors-controller-chooses-the-order-of-the-copies`.
- **Issue**: #14746.
