# Whether two exchanges of what counters give cancel out

- **Question**: "+1/+1 counters give -1/-1 and -1/-1 counters give +1/+1." With
  two Uh, Squen & Cragg Made a Cards on the battlefield, does a +1/+1 counter
  give -1/-1, or +1/+1 again?
- **Rules**: CR 122.1a and 613.4c say what a counter gives; no rule speaks of an
  effect changing that, and the card has no rulings. CR of 2026-11-06.
- **Decision**: -1/-1. The card says what each kind of counter gives, and two
  saying the same thing agree, as two effects setting one base power do.
- **Rejected**: Each enchantment turning over what the other left, so that two
  change nothing: the card names the amounts and does not say "instead" or
  "switch".
- **Site**: `Modification.ExchangeCounterBonuses`, read in
  `Parun.Engine.Projection.counterGives`, proved by
  `data/scenarios/uh-squen-cragg-made-a-card-exchanges-what-plus-and-minus-counters-give.json`.
- **Issue**: #16880.
