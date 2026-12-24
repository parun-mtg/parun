# What Printlifter Ooze's "other creatures" are other than

- **Question**: Printlifter Ooze's Ooze token "enters with X +1/+1 counters on
  it, where X is the number of other creatures you control". Other than the
  token, so Printlifter Ooze counts itself, or other than Printlifter Ooze?
  Turned face up alone it makes a 1/1, or a 0/0 that dies.
- **Rules**: CR 608.2h, 704.5f; the card's rulings of 2024-02-02 don't address
  X; CR of 2026-11-06.
- **Decision**: Other than the token, the one object the sentence names, as in
  "What Hotel of Fears' 'another creature' excludes".
- **Rejected**: Other than the ability's source, which that sentence never
  mentions. "Another creature you control" in the sentence before is written
  beside "this creature", which it excludes.
- **Site**: `data/cards/printlifter-ooze.json`, whose count is taken before the
  token enters and so excludes nothing, proved by the scenario
  `printlifter-ooze-turned-up-alone-counts-itself-for-its-tokens-counter`.
- **Issue**: #15492.
