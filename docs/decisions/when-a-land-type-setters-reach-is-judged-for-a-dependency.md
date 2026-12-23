# When a land-type setter's reach is judged for a dependency

- **Question**: Alice controls Slivdrazi Monstrosity, a newer Ashaya, Soul of
  the Wild, and Blood Moon. Blood Moon will take Slivdrazi's "Eldrazi you
  control are Slivers" (CR 305.7), but only once Ashaya has made Slivdrazi a
  land. Does that ability's effect already depend on Blood Moon's before
  Ashaya's effect has applied?
- **Rules**: CR 305.7, 613.6, 613.8a-c; CR of 2026-11-06. No ruling covers it.
- **Decision**: Yes. "Applying the other" is judged where the setter would
  apply, after the effects it waits for (CR 613.8b). So Slivdrazi's effect
  waits for Blood Moon's, whatever the timestamps, and never starts. An effect
  the setter itself waits for is judged on the board as it stands: two Ashayas
  each start applying.
- **Rejected**: Judging only the board as it stands. Slivdrazi's older effect
  would be independent, apply first and keep applying (CR 613.6), and a newer
  one would not. CR 613.8c's reevaluation supports that reading, and #1489
  argued it; #4756 settled the other.
- **Site**: `Parun.Engine.Projection.projectDecidingFrom`'s `endsAbility`,
  proved by the scenarios
  `cr-305-7-blood-moon-strips-an-ashaya-animated-slivdrazi-older` and
  `cr-305-7-blood-moon-strips-an-ashaya-animated-blood-moon-older`.
- **Issue**: #15216, after #4756.
