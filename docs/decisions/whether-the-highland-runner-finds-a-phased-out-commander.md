# Whether The Highland Runner finds a phased-out commander

- **Question**: "Each of your commanders stop being commanders this game.
  Shuffle them into your library." Does that reach a commander that is phased
  out, which is treated as though it does not exist?
- **Rules**: CR 702.26b, 903.3, 903.4a; no ruling; CR of 2026-11-06.
- **Decision**: Yes, for both sentences, as it reaches one in any zone or under
  another player's control. The designation is an attribute of the card and not
  of the permanent, and the card is still its owner's.
- **Rejected**: Leaving it a commander: it would phase in as the only commander
  left, against "each". Ending the designation but leaving the permanent:
  "them" is the same commanders.
- **Site**: `Parun.Engine.Commander.commandersOf`, read by the `EachCommander`
  arm of `Parun.Engine.Resolve.Slots.objectRefObjects`, proved by the scenario
  `commander/the-highland-runner-shuffles-in-a-stolen-and-a-phased-out-commander`.
- **Issue**: #16857.
