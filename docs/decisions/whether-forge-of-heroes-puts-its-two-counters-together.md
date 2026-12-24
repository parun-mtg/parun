# Whether Forge of Heroes puts its two counters together

- **Question**: "Put a +1/+1 counter on it if it's a creature and a loyalty
  counter on it if it's a planeswalker." On a commander that is both, is that
  one placement of two counters or two of one? All Will Be One triggers once
  for 2 damage, or twice for 1.
- **Rules**: CR 608.2f, 603.2c; the ruling of 2018-07-13 says it "receives both
  kinds of counters", not when; CR of 2026-11-06.
- **Decision**: One placement. The sentence gives one "put", so one action, by
  "Whether two create instructions joined by 'and' are one creation".
- **Rejected**: A placement for each condition, in the order written (CR
  608.2c). Teyo, Diamondblade Mage's data does that, its card repeating the
  verb in a second sentence.
- **Site**: the `also` of `data/cards/forge-of-heroes.json`'s `PutCounters`,
  proved by the scenario
  `all-will-be-one-triggers-once-for-both-counters-forge-of-heroes-puts-on-gideon`.
- **Issue**: #15615.
