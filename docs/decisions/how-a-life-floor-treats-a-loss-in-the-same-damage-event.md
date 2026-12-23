# How a life floor treats a loss in the same damage event

- **Question**: CR 120.4d's Worship example judges a floor on what the whole event
  leaves, counting a gain. A damage event's results can also include a loss that
  is not damage, as when Tainted Remedy replaces a lifelink gain. Bob at 8 with
  Elderscale Wurm is dealt 5 and loses 2. How much does the damage take?
- **Rules**: CR 119.3, 120.4c, 120.4d; Elderscale Wurm's ruling of 2012-07-01,
  "doesn't affect the loss or payment of life"; Worship's of 2004-10-04; CR of
  2026-11-06.
- **Decision**: The event's other results count first, as the example counts a
  gain, and the damage may take the total no lower than the floor. A total
  such a result has already taken below it takes nothing. Bob ends at 6.
- **Rejected**: 5, flooring the damage alone and then taking the loss, which
  ignores the event's other results as the example does not. 7, flooring the whole
  event, which affects a loss the rulings say it doesn't.
- **Site**: `Parun.Engine.Replacement.changesLoss`, through `breaches`, and
  `Parun.Engine.Event.Core`'s
  `LeaveAtLeast` arm, proved by the scenario
  `cr-120-4c-elderscale-wurm-reads-the-life-before-tainted-remedy-s-loss-from-the-same-damage`.
- **Issue**: #5809.
