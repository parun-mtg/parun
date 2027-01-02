# Which layer a set mana cost or mana value applies in

- **Question**: Thought Partition sets a card's mana cost and Irrefutable
  Evidence its own mana value. Neither is a change CR 613.1's layers name, so
  when do they apply?
- **Rules**: CR 202.2, 613.1, 613.1c, 613.1e, 613.1f, 613.6; CR of 2026-11-06.
- **Decision**: In layer 3, with the changes to text. A cost set there is what
  every later layer reads, and the white Thought Partition gives in layer 5
  overrides the colorlessness of {5}. Irrefutable Evidence under Yixlid Jailer
  still has mana value 10, its effect having begun before layer 6 took the
  ability (CR 613.6), while its trigger is gone.
- **Rejected**: After every layer, with CR 613.11's rules changes: an effect
  reading a mana value or a mana cost within the layers would miss the change,
  and a card's colors would disagree with its cost.
- **Site**: `Parun.Engine.Projection.layer`, proved by the scenarios
  `data/scenarios/thought-partition-makes-a-revealed-spell-white-and-cost-five.json`
  and `data/scenarios/irrefutable-evidence-under-yixlid-jailer-draws-nothing.json`.
- **Issue**: #16889.
