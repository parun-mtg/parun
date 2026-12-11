# Whether a lifelink gain's replacement loss joins the damage's loss

- **Question**: Alice controls Ob Nixilis, Captive Kingpin, Exquisite Blood and
  Tainted Remedy. In one combat damage step bob is dealt 1 and his lifelinker
  deals 1, so he loses 1 to the damage and 1 in place of the gain. One loss of
  2, or two of 1?
- **Rules**: CR 119.3, 120.3f, 120.4d, 614.6; CR of 2026-11-06. Ob
  Nixilis's ruling (2023-05-12) totals combat damage and says nothing of a loss
  that is no damage.
- **Decision**: Two. The loss Tainted Remedy makes happens in the gain's place
  (CR 614.6), a life change of its own beside the damage's. It is still a
  result of the damage event for a floor's read: "How a life floor treats a
  loss in the same damage event". Exquisite Blood triggers twice and Ob
  Nixilis sees bob lose exactly 1.
- **Rejected**: One loss of 2, summing every loss a player takes in the step,
  which also leaves Exquisite Blood seeing two.
- **Site**: `Parun.Engine.Event.Match`'s `LifeChanges` arm, proved by the
  scenario
  `cr-702-15e-tainted-remedy-s-loss-of-a-lifelink-gain-is-its-own-exactly-1-for-ob-nixilis`.
- **Issue**: #9254.
