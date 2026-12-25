# Whether Twists and Turns replaces each of Topography Tracker's explores

- **Question**: A creature would explore under both Topography Tracker and
  Twists and Turns, and its controller applies Topography Tracker first. Does
  Twists and Turns' scry come before each of the two explores, or once?
- **Rules**: CR 614.5, 616.1f, 701.44a; CR of 2026-11-06. Thought Reflection's
  rulings of 2020-08-07 have a second "draw two cards instead" effect replace
  each draw of the first's two.
- **Decision**: Before each. "It explores, then it explores again" is two
  explores, each an event Twists and Turns has not yet applied to. Applied
  first, it scries once, and Topography Tracker replaces the explore after it.
- **Rejected**: Once in either order, which reads the two explores as one event
  that Twists and Turns gets one opportunity at.
- **Site**: `Parun.Engine.Resolve.Common.exploreSpent` and
  `Parun.Engine.Replacement.matchesPrinted`'s PerformerR arm, proved by the
  scenario
  `topography-tracker-applied-before-twists-and-turns-scries-before-each-explore`.
- **Issue**: #15867.
