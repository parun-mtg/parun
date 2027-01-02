# What a mana cost set on a card with several faces does

- **Question**: Thought Partition makes a card's "mana cost perpetually become
  {5}". A split, modal double-faced, adventurer, Room or prototype card has more
  than one. Which of them changes?
- **Rules**: CR 202.1, 202.3, 709.4b, 709.5e, 712.6a, 719.3b; no rule names an
  effect that sets a mana cost; CR of 2026-11-06.
- **Decision**: Every one. The card's mana cost is {5} and its mana value 5,
  each face is cast for {5}, a split card fused for {5} in all, a prototyped cast
  pays {5}, and a locked door costs {5} to unlock. A cost stated as the card's
  mana cost follows; an alternative cost (CR 118.9) does not. A land face with no
  mana cost gains none, so it is still played for nothing.
- **Rejected**: Giving each half {5} and the split card the {5}{5} CR 709.4b
  combines them into: the effect sets the card's one cost. Changing only the
  front face, or the halves' printed costs
  together, which would leave the card's mana cost and its faces' in
  disagreement. Leaving the prototype's own cost, since CR 719.3b's replaces the
  printed cost, and the effect applies over either.
- **Site**: `Parun.Engine.Projection.View.statedCost` and `withManaCostSet`,
  proved by the `thought-partition-*` scenarios.
- **Issue**: #16889.
