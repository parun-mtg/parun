# Whether a reversed cast turns a face-down card back down

- **Question**: CR 406.3a turns a face-down exiled card up "just before" the
  announcement. Does CR 734.1 undo that when the cast is reversed?
- **Rules**: CR 406.3a, 601.2, 734.1; CR of 2026-11-06.
- **Decision**: No. The turn precedes the action reversed, so the card stays up,
  and Riftsweeper may now target it.
- **Rejected**: Turning it back down, on CR 734.1's "the entire action is
  reversed", whose list of the irreversible omits the turn: the turn precedes
  the announcement that begins the action (CR 601.2), so it is no part of it.
- **Site**: `Parun.Engine.Cast.castSpellWith`, the `turnedUpForPlay` step ahead of
  `before`, proved by the scenario
  `data/scenarios/cast-permission/cr-406-3a-a-reversed-cast-leaves-the-card-urianger-exiled-face-down-face-up.json`.
- **Issue**: none.
