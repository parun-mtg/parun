# When a same-layer "as long as" clause depends on another

- **Question**: CR 613.8a makes an effect depend on another whose applying would
  change its existence. An "as long as" clause reading a peer's grant: does it
  depend on that peer however the peer's own clause answers now, or only while
  applying the peer would grant something? It decides whether a ring of three
  such clauses with one negation is a loop.
- **Rules**: CR 611.3a, 613.1f, 613.8a, 613.8b; CR of 2026-11-06.
- **Decision**: Whenever the peer's answer, flipped in any state the settling
  sweeps visit, flips the clause's own. The ring is one loop, applied in
  timestamp order: of a Heron flying for a flying Fish, a Carp for a flying Snake
  and an Adder for no flying Bird, in that order, only the Adder flies.
- **Rejected**: Asking only the current state, so a peer whose clause is false
  now has nothing to apply and its reader is independent; the Heron applies
  first, unflying, and the Carp then waits for the Adder, so both the Carp and
  the Adder fly.
- **Site**: `Parun.Engine.Projection.conditionHolds`, proved on Synthetic
  Looping Heron, Carp and Adder by the scenario
  `cr-613-8b-a-ring-of-as-long-as-clauses-applies-in-timestamp-order`.
  Escaped Shapeshifter is a printed positive edge; no printing is a negative one.
- **Issue**: #11463.
