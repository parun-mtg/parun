# Whether a natural 20 rerolled away was rolled

- **Question**: Critical Hit triggers "when you roll a natural 20". A d20 comes
  up 20 and Wall of Fortune rerolls it to 4. Did its roller roll a natural 20?
  And does a reroll to 20 trigger once or twice, the reroll being a roll of its
  own (Pippa, Duchess of Dice's ruling)?
- **Rules**: CR 706.2, 706.2b, 603.2; Critical Hit has no ruling, and Grave
  Endeavor's of 2021-07-23 restates CR 706.2's natural result without
  reaching a reroll; CR of 2026-11-06.
- **Decision**: Yes, and once. Each roll, the original and each reroll, is
  read once at the face it came up: CR 706.2's natural result is the face
  "before any modifiers", CR 706.2b files a reroll among the modifiers, and the
  reminder text reads "a roll that displays 20". So 20 rerolled to 4, 4
  rerolled to 20 and 7 rerolled to 20 then 4 each trigger once, and 20
  rerolled to 20 twice. A reroll is what "Which result a reroll's trigger
  reads" says: a roll of its own that modifies the original roll.
- **Rejected**: Reading each die once, at its face after its last reroll. CR
  706.2b has a reroll modify "the natural result", which leaves that reading
  open, but it drops a roll that displayed 20, the reminder text's own test.
- **Site**: `Parun.Engine.Resolve.Effect.throwSettled`'s `rethrow` and
  `recordRerolls`, and `Parun.Engine.Resolve.Common.recordRoll`, proved by
  the scenarios `critical-hit-returns-for-a-natural-20-rerolled-away`,
  `critical-hit-returns-once-for-a-20-rerolled-between-two-rerolls` and
  `critical-hit-triggers-twice-for-a-20-rerolled-to-20`.
- **Issue**: none.
