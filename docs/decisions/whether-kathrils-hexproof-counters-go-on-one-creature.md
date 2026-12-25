# Whether Kathril's hexproof counters go on one creature

- **Question**: Kathril, Aspect Warper puts "a hexproof counter on any creature
  you control", and with hexproof, hexproof from white and hexproof from black
  among the cards in your graveyard, a counter of each. Is one creature chosen
  for all three, or one for each counter?
- **Rules**: CR 122.1b, 608.2d, 702.1c, 702.11d; CR of 2026-11-06. The rulings
  say a counter of each variant "will be put onto a creature", and that "the
  counters don't need to all be put on the same creature".
- **Decision**: One creature for each counter, all chosen before any of the
  variants' counters is put.
- **Rejected**: One creature for every variant, reading the hexproof step as one
  choice. The second ruling limits no counter, and each variant is its own kind
  of counter.
- **Site**: `Parun.Engine.Resolve.Arms.Counters.putCounterOfEachKind`, proved by
  the scenario
  `kathril-aspect-warper-puts-a-counter-for-each-hexproof-variant-in-the-graveyard`.
- **Issue**: #15933.
