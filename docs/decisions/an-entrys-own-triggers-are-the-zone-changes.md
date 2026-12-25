# An entry's own triggers are the zone change's

- **Question**: A permanent can enter with counters on it (a Saga's lore
  counter, CR 715.3a) or attached to something (an Aura). A chapter I ability,
  or a "whenever counters are put" or "becomes attached" ability, triggers on
  that. Does a permanent entering "cause" it, so that Yarok, the Desecrated
  makes it trigger an additional time and Hushwing Gryff silences it?
- **Rules**: CR 603.2c, 603.2d, 603.6a, 603.6d, 613.11, 122.6, 303.4f, 608.3c,
  715.2b, 715.3a; CR of 2026-11-06. No ruling: none of Yarok, Panharmonicon,
  Elesh Norn, Mother of Machines, Torpor Orb, Strict Proctor or any Saga has
  one on it.
- **Decision**: No. Only abilities triggering on the zone change itself are
  multiplied or silenced. A counter put as the permanent enters is part of the
  entry event (CR 603.6d, 715.3a) and an attachment made as it enters comes with
  the move (CR 303.4f, 608.3c), but the trigger event of such an ability is the
  counter or the attachment, not the permanent entering (CR 715.2b, 122.6; The
  Raven's Warning, 2021-02-05).
  Turning a permanent face up is the same (CR 702.37b, 708.11): Panoptic
  Projektor doubles an ability triggering on the turning, not one triggering on
  a counter put as the permanent is turned.
- **Rejected**: Treating every event that happens because a permanent entered
  as caused by the entry. CR 715.2b's trigger event is the lore counter being
  put, which CR 122.6 counts whether or not the Saga is entering, so the
  entry is at most its occasion.
- **Site**: `Parun.Engine.Event.Match.entryTriggers` and
  `additionalMoveTriggers`, which `Parun.Engine.Event.Trigger.eventTriggersGiven`
  asks only of a move onto the battlefield, and `additionalPlayerTriggers`,
  which reads `GameEvent.TurnedFaceUp` alone as the turning. Proved by the
  scenarios yarok-the-desecrated-doesn-t-double-a-saga-s-chapter-i,
  strict-proctor-ignores-a-saga-s-chapter-i-its-entering-lore-counter-triggers
  and panoptic-projektor-leaves-as-turned-face-up-and-its-counters-triggers-alone.
- **Issue**: #5837, #15857.
