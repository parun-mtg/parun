# Whether an offer declined stands once another throw changes

- **Question**: Chaos Dragon's d20s land 10 for alice and 5 for bob, and alice
  declines to reroll hers. Bob then rerolls his into a 15. May alice now take
  what she declined?
- **Rules**: CR 101.4, 101.4d, 608.2f, 706.2b; Monitor Monitor's ruling (its
  payer decides right after seeing the result and can't wait and use it later);
  Goblin Bookie's "Activate only any time it makes sense"; CR of 2026-11-06.
- **Decision**: An ability activated inside the window (Goblin Bookie) is
  offered again, over a die or a coin, in APNAP order, until every player leaves
  every throw as it stands. A static "you may reroll" (Clam-I-Am, Wall of
  Fortune, Monitor Monitor) declined over a die stays declined over that die.
- **Rejected**: One chance each: it would deny an activation at a time that
  makes sense. Offering everything again: it lets Monitor Monitor's payer wait,
  against its ruling.
- **Site**: `Parun.Engine.Throwing.offering` and
  `Parun.Engine.Resolve.Effect.throwSettled`'s `reopened`, proved by the scenario
  `cr-101-4d-a-reroll-declined-is-offered-again-once-another-player-rerolls`.
- **Issue**: #14776.
