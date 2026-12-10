# Whether a player leaving ends a control-on-entry replacement

- **Question**: CR 800.4a ends "any effects which give that player control
  of any objects" when they leave. Does that reach a floating replacement
  making permanents enter under their control (Gather Specimens), for objects
  that do not exist yet?
- **Rules**: CR 800.4a, 109.5, 616.1b, 800.4b; CR of 2026-11-06.
- **Decision**: Yes. The departing player's control-on-entry rows end; their
  other rows, such as shields, stay. CR 800.4b stays the backstop for other
  entries naming a departed player.
- **Rejected**: Leaving the row for CR 800.4b to catch each entry: its
  "remains in its current zone" cannot be expressed once the entrant is
  materialised, and a surviving row stays a CR 616.1b candidate beside live
  ones.
- **Site**: `Parun.Engine.Departure.controlEffectsEnd` and
  `givesControlOnEntryTo`, proved by `Parun.ReplacementSpec`'s "CR 616.1b a
  departed player's row is not a candidate, so carol is not asked" and the
  scenario "CR 800.4a a departing player's shield is not a control effect, so
  it stays".
- **Issue**: #592.
