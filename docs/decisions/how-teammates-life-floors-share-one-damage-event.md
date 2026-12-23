# How teammates' life floors share one damage event

- **Question**: In Two-Headed Giant the team at 4 is dealt 3 at alice and 1 at
  bob at once, and each controls Worship. Each floor reads the team's total (CR
  810.9a) and the event's other results. Whose loss does the floor cut?
  Likewise when one effect makes both lose life and each controls Enduring
  Angel.
- **Rules**: CR 101.4, 120.4d, 608.2f, 614.5, 616.1, 805.6, 810.9, 810.9a; CR of
  2026-11-06.
- **Decision**: The players settle in APNAP order, each counting a teammate's
  loss as settled if that teammate came first and as proposed if not. Alice's
  3 is cut to 2 and bob loses his 1; the team ends at 1. A lone floor each is
  no CR 616.1 choice, so CR 805.6 asks no team for an order. Losses of life one
  effect makes at once (CR 608.2f) settle the same way: the rules make each
  count toward the other's floor, but not in which order they settle.
- **Rejected**: Each floor against the other's proposed loss alone, which cuts
  alice's 3 to 2 and bob's 1 to 0 and leaves the team at 2, above the floor
  neither Worship needed. Asking the team the order: no player has a choice
  to make.
- **Site**: `Parun.Engine.Event.Propose.settleLosses`, proved by the scenarios
  `cr-120-4d-two-teammates-worships-settle-in-seat-order` and
  `torment-of-hailfire-s-loss-of-a-shared-life-total-meets-one-teammate-s-enduring-angel`.
- **Issue**: #9254, #15023.
