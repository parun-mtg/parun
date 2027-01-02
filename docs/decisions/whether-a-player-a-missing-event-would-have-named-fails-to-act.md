# Whether a player a missing event would have named fails to act

- **Question**: Trigger Happy has Urgoros, the Empty One's ability trigger with
  no combat damage dealt: "that player discards a card at random. If the player
  can't, you draw a card." There is no "that player". Is the card drawn? Red
  Smothering Tithe's "If the player doesn't" asks the same.
- **Rules**: CR 101.3, 608.2c; Trigger Happy's ruling of 2022-10-07, that the
  parts of an effect which can't determine the information they need do nothing.
  CR of 2026-11-06.
- **Decision**: Yes. The discard is such a part and does nothing, so no player
  discarded, and the draw itself needs nothing from the event.
- **Rejected**: No, the second sentence naming the same missing player. That
  reads the ruling as ending an effect at its first part that finds nothing,
  where it says only that part does nothing.
- **Site**: `Parun.Engine.Event.Delayed.force`, whose `Binding.unfilled` slots
  name nobody, proved by the scenario
  `trigger-happy-on-urgoros-draws-its-caster-a-card`.
- **Issue**: #16844.
