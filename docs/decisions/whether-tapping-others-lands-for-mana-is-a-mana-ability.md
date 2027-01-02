# Whether tapping others' lands for mana is a mana ability

- **Question**: Trampled Lotus's "Tap up to three lands your opponents control
  for mana. This ability has splitter second. (It can't be responded to. By,
  like, anything.)" has its controller activate the lands' mana abilities. Is it
  a mana ability itself, and who activates the lands'?
- **Rules**: CR 106.12, 109.4a, 602.2, 605.1a, 605.3b (CR of 2026-11-06); the card
  has no rulings, and "splitter second" is no keyword of the rules.
- **Decision**: It is one: it has no target and adds mana to a player's pool as
  it resolves, so it never uses the stack, and splitter second, which would
  only keep players from responding, has nothing left to do and is written
  nowhere in the card's data. The Lotus's controller activates a mana ability
  with {T} in its cost of each land chosen, pays the rest of that cost, picks
  among several, and gets the mana.
- **Rejected**: An ability that uses the stack, the mana being the lands'
  abilities' and not its own, with split second. The mana would reach the pool
  as a mana ability's effect either way, and its reminder text admits no
  response at all, mana abilities and triggered abilities included.
- **Site**: `Parun.Engine.ManaAbility.tapsOthers`. Proved by the scenarios
  `trampled-lotus-*`.
- **Issue**: #16835.
