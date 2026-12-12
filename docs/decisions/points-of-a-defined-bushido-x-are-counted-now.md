# Points of a defined bushido X are counted now

- **Question**: Takeno, Samurai General counts "each point of bushido" a
  creature has. Fumiko the Lowblood has "bushido X, where X is the number of
  attacking creatures". Outside its trigger, how many points is that?
- **Rules**: CR 107.3c, 107.3i, 702.45a; CR of 2026-11-06.
- **Decision**: X as its text defines it at the moment Takeno's effect is
  applied: the creatures attacking then, 0 out of combat.
- **Rejected**: 0 always, reading CR 107.3c's "while that spell or ability is
  on the stack" as the only time X has a value; the text defines X without
  reference to the stack, and CR 107.3i gives an object's X a value at any
  given time.
- **Site**: `Parun.Engine.Quantity`'s `Measure.TotalKeywordValue` arm, proved
  by `data/scenarios/takeno-gives-fumiko-a-point-per-attacking-creature.json`.
- **Issue**: none.
