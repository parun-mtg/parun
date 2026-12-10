# Whether a reversed cast turns a face-down card back down

- **Question**: CR 406.3a turns a face-down exiled card up "just before" the
  announcement. Does CR 734.1 undo that when the cast is reversed?
- **Rules**: CR 406.3a, 601.2, 734.1; CR of 2026-11-06.
- **Decision**: No. The turn precedes the action reversed, so the card stays up,
  and Riftsweeper may now target it.
- **Rejected**: Turning it back down, because CR 734.1's list of the irreversible
  omits it. The 2026-11-04 audit preferred this, moderate confidence, on that
  closed list.
- **Site**: `Parun.Engine.Cast.castSpellWith`, the `turnedUpForPlay` step ahead of
  `before`. No test names it.
- **Issue**: none.
