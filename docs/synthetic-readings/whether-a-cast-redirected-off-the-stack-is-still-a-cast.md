# Whether a cast redirected off the stack is still a cast

- **Question**: A CR 614 replacement sends a card being cast somewhere other
  than the stack (Synthetic Stack Interdiction). Does the cast rewind, stop,
  or complete?
- **Rules**: CR 601.2i, 601.2a, 601.2e, 614.6, 709.3a, 709.4; CR of
  2026-11-06.
- **Decision**: Only the arrival is replaced. CR 601.2b-i run on: targets
  chosen, costs paid, and the spell becomes cast, so "whenever you cast"
  triggers fire. The card shows CR 709.4's combined view where it lands.
- **Rejected**: Rewinding: CR 601.2's preamble returns the game when a player can't
  comply with a step, CR 112.1 leaves no spell for the later steps, and a cancelled
  move does rewind. But here the step was carried out as modified (CR 614.6).
  Stopping partway: no rule ends a cast midway.
- **Site**: `Parun.Engine.Cast.castSpellWith`, the `Event.changeZoneCasting`
  step, proved by `Parun.CastRestrictionSpec`'s "CR 601.2i a cast redirected
  off the stack is still a cast" and "CR 709.4 a cast redirected off the stack
  keeps both halves".
- **Issue**: none; #781 settled the face ordering beside it.
