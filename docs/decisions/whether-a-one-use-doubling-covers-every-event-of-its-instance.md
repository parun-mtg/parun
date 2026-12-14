# Whether a one-use doubling covers every event of its instance

- **Question**: Impulsive Maneuvers' won flip doubles "the next time that
  creature would deal combat damage this turn". A blocked trampler deals
  combat damage to its blocker and to the player at once. Is all of it
  doubled, or one event's?
- **Rules**: CR 510.2, 614.1a, 615.8; the card's one ruling is silent; CR of
  2026-11-06.
- **Decision**: All of it. Simultaneous damage is one "next time", CR 615.8's
  instance, which the same card's lost flip prevents whole; the row is spent
  as the simultaneous action ends.
- **Rejected**: The first event only. CR 615.8 defines the instance for
  prevention alone, but reading it otherwise here would split one sentence's
  "next time" two ways on one card.
- **Site**: `Parun.Engine.Event.Core`'s `DamageRewrite.Scale` arm, through
  `Parun.Engine.Replacement.holdUse`, proved by the scenario
  "impulsive-maneuvers-doubles-a-tramplers-damage-to-its-blocker-and-the-player".
- **Issue**: #13006.
