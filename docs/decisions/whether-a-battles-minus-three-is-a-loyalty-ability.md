# Whether a battle's "-3" is a loyalty ability

- **Question**: Invasion Specialist gives battles you control "-3: You draw a
  card and lose 1 life", activated "by removing three defense counters". Is it
  a loyalty ability, at sorcery speed and once a turn?
- **Rules**: CR 606.1, 606.2, 606.3, 606.4, 310.4; CR of 2026-11-06. Scryfall
  lists no rulings.
- **Decision**: No. It is an ordinary activated ability whose cost is removing
  three defense counters, so it may be activated any time its controller has
  priority, and again while the counters last.
- **Rejected**: A loyalty ability: CR 606.2 makes one of a loyalty symbol in
  the cost, and CR 606.4 pays that symbol in loyalty counters, which a battle
  hasn't. The reminder text states the counters and no timing.
- **Site**: `data/cards/invasion-specialist.json`, proved by the scenario
  `invasion-specialist-lets-you-remove-three-defense-counters-for-a-card`.
- **Issue**: #16710.
