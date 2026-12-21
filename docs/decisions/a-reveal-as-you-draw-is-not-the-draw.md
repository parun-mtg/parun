# A reveal as you draw is not the draw

- **Question**: Krang, the All-Powerful doubles a triggered ability that "a
  player drawing a card causes" to trigger. God-Eternal Kefnet (likewise
  Keranos, God of Storms, Primitive Etchings, Rowen, Booby Trap, Sea of Sand
  and Inquisitor Eisenhorn) triggers on a card revealed as it is drawn. Does
  the draw cause that trigger, so that it triggers an additional time?
- **Rules**: CR 603.2d, 121.1, 121.9, 701.20a; CR of 2026-11-06. No ruling:
  Krang's rulings (2026-01-27) and Kefnet's (2019-05-03) say nothing on it.
- **Decision**: No. The trigger event is the reveal (CR 701.20a, "revealing a
  card causes a triggered ability to trigger"), a separate act CR 121.9 makes
  optional and lets the player choose after looking at the card. The draw is
  its occasion, as a permanent entering is of the counters it enters with
  (an-entrys-own-triggers-are-the-zone-changes.md).
- **Rejected**: Doubling it because the reveal happens as the card is drawn.
  The draw is putting the card into the hand (CR 121.1), which happens whether
  or not the player reveals, so it alone cannot be what makes the ability
  trigger.
- **Site**: `Parun.Engine.Event.Match.additionalPlayerTriggers`, which reads
  `GameEvent.Revealed` as no draw. Proved by the scenario
  cr-603-2d-krang-does-not-double-kefnet-s-trigger-on-a-card-revealed-as-drawn.
- **Issue**: #13972.
