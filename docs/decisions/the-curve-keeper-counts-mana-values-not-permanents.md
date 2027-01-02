# The Curve Keeper counts mana values, not permanents

- **Question**: The Curve Keeper's X is "the greatest number of consecutive
  nonland, nontoken permanents in a mana curve you control". With permanents of
  mana value 3, 4 and 4, is that two or three?
- **Rules**: CR 202.3; CR of 2026-11-06. "Mana curve" is defined nowhere, and
  the card has no ruling.
- **Decision**: two. X is the length of the longest run of consecutive mana
  values, each counted once however many permanents have it, and 0 with no such
  permanent.
- **Rejected**: three, every permanent in the run counting. The printed example
  gives one permanent for each step of the curve and calls a missing value a
  gap, so it is values that are consecutive.
- **Site**: `Parun.Engine.Count`'s `Aggregation.LongestRun` arm, proved by
  `data/scenarios/the-curve-keeper-counts-its-longest-run-of-mana-values.json`.
- **Issue**: #16831.
