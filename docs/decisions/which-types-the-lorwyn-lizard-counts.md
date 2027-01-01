# Which types The Lorwyn Lizard counts

- **Question**: The Lorwyn Lizard draws for "a creature spell with a Lorwyn
  creature type you don't already control", and adds more mana "if you control
  all eight". What controls a type, does a changeling, and how often does one
  spell draw?
- **Rules**: CR 109.2, 205.3m, 603.2, 702.73a; no rulings (searched
  2027-01-01); CR of 2026-11-06.
- **Decision**: You control a type while a creature you control has it, a
  changeling's every type included. A spell draws once, however many of its
  types are new. "All eight" are the eight X counts, so a changeling gives
  none of them.
- **Rejected**: A kindred noncreature permanent controlling its types: the
  card's other ability counts types among creatures. A draw for each new type:
  the trigger event is the cast, which happens once (CR 603.2). Changelings
  completing the eight: one changeling would add ten mana where X is 1.
- **Site**: `data/cards/the-lorwyn-lizard.json`. Proved by `data/scenarios`'
  `the-lorwyn-lizard-draws-once-for-a-creature-spell-with-a-lorwyn-type-you-lack`
  and `the-lorwyn-lizard-counts-each-type-once-and-no-changeling-for-its-mana`.
- **Issue**: #16811.
