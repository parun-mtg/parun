# What the result of a roll of several dice is

- **Question**: Vexing Puzzlebox gets charge counters "equal to the result"
  whenever you roll one or more dice. What is that number where the roll kept
  several dice and its instruction reads them one at a time: uses one (Grave
  Endeavor), reads each (Celebr-8000) or counts them (Luck Bobblehead)?
- **Rules**: CR 706.2, 706.4, 706.6; the Puzzlebox's rulings take the result
  after a number added to the roll, and without an ignored die, but name no
  number for several kept dice. CR of 2026-11-06.
- **Decision**: The total of every result the roll kept, however the
  instruction reads them. A reroll of several dice is a roll of its own and
  counts the total it came up ("Which result a reroll's trigger reads").
- **Rejected**: The highest result, or the one the roller chose: each leaves
  out a die the roll kept, where the ruling leaves out only ignored ones, and
  only some instructions choose.
- **Site**: `Parun.Engine.Resolve.Common.rolledDice`, proved by the scenarios
  `vexing-puzzlebox-counts-every-result-when-the-roller-uses-one`,
  `vexing-puzzlebox-counts-every-result-when-each-is-read-on-its-own`,
  `vexing-puzzlebox-counts-every-result-when-the-results-are-counted` and
  `vexing-puzzlebox-totals-a-reroll-of-several-dice`.
- **Issue**: none.
