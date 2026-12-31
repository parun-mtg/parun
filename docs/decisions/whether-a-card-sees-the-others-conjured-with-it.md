# Whether a card sees the others conjured with it

- **Question**: Swine Rebellion conjures each card from the Three Pigs spellbook
  onto the battlefield at once. Does the Third Little Pig among them trigger for
  the other two ("whenever you conjure one or more other cards")?
- **Rules**: CR 603.6a, 603.2c; CR of 2026-11-06. Conjure is Arena's and not in
  the CR, and neither card has a ruling.
- **Decision**: Yes, once. It is read as "whenever another creature enters" is of
  permanents entering together.
- **Rejected**: Looking for triggers only as the board was before the conjure,
  which is how leaves-the-battlefield abilities work (CR 603.10a) and nothing
  makes this one of them.
- **Site**: `Parun.Engine.Resolve.Arms.Objects.conjure`, proved by the scenario
  `swine-rebellion-conjures-each-pig-at-once-for-three-boars-with-different-names`.
- **Issue**: #16657.
