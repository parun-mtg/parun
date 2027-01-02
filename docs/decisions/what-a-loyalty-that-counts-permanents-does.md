# What a loyalty that counts permanents does

- **Question**: "The number of loyalty counters on B.O.B. is equal to the
  number of Beebles you control" is in no rule. Are there counters to
  proliferate, double or refuse, when are the Beebles created or sacrificed,
  and is creating them an effect?
- **Rules**: CR 122.1e, 306.5c, 306.8, 606.4, 606.6, 614.16, 701.21a, 704.5i;
  CR of 2026-11-06. B.O.B.'s rulings of 2020-02-29 force that every Beeble
  counts, that its controller chooses each sacrifice, before state-based
  actions, and that Doubling Season doubles no Beeble a loyalty cost creates
  while Primal Vigor does.
- **Decision**: The count is the loyalty counters on it, for whatever reads
  them, and none is stored. What would put loyalty counters on it is settled as
  that first, so a counter replacement or prohibition applies, and its
  controller then creates that many tokens; what would remove some has them
  sacrifice that many, all if short. Both follow the payment, damage or
  instruction at once, and are the cost's where it was one: a loyalty an effect
  gives creates tokens by an effect, which Doubling Season doubles as it did
  the counters. A Beeble that arrives or leaves otherwise puts and removes no
  counter, and a \[-1] is payable with any Beeble, one that can't be sacrificed
  included.
- **Rejected**: Storing counters and syncing them with the Beebles: a Beeble
  leaving would be a removal, for triggers to see. Tokens alone, with no
  counter to replace: the ruling has a \[+1] "put" loyalty counters on B.O.B.
  Doubling an effect's gain once: the counters and the tokens are two events,
  and Doubling Season has a sentence for each.
- **Site**: `Parun.Engine.Count.countersGiven`;
  `Parun.Engine.Event.Counters.oweLoyalty`, paid by
  `Parun.Engine.Event.Loyalty.settleLoyalty`. Proved by the scenarios under
  `data/scenarios/b-o-b-bevy-of-beebles/`.
- **Issue**: #16900.
