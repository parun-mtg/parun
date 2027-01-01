# Whether two Fioran Reformists make two democracies

- **Question**: "Democracy is in effect until Fioran Reformist leaves the
  battlefield." With two Reformists, does a player with the most creatures draw
  one card at their end step or two?
- **Rules**: CR 726.3 allows one monarch; the CR has no democracy, and the card
  has no rulings. CR of 2026-11-06.
- **Decision**: One card. Democracy stands where the monarchy did, one thing
  however many Reformists keep it in effect, and lasts until the last of them
  leaves. Its end step ability triggers once for the step, from one Reformist,
  and that one's controller controls it.
- **Rejected**: An ability of each Reformist, as CR 603.2c has of any other
  card's: the card says democracy is in effect, not that it has the ability.
- **Site**: `Parun.Types.TriggerLimit.SharedByBearers`, applied in
  `Parun.Engine.Event.Limit.sharedOnce`, proved by
  `data/scenarios/two-fioran-reformists-are-one-democracy-that-draws-one-card.json`.
- **Issue**: #16832.
