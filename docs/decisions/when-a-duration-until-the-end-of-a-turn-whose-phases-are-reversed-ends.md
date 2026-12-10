# When a duration until the end of a turn whose phases are reversed ends

- **Question**: Topsy Turvy puts a turn's cleanup step second. Reckless
  Impulse's "until the end of your next turn" during that turn: does it end at
  that cleanup step, where CR 514.2 ends "until end of turn" effects, or when
  the turn ends after its beginning phase?
- **Rules**: CR 500.1, 514.2, 611.2a, 725.1f; Topsy Turvy's rulings of
  2020-02-29 are silent. CR of 2026-11-06.
- **Decision**: When the turn ends: at a cleanup step only when nothing but
  cleanup steps follows it, otherwise after the turn's last step. "This turn"
  and "until end of turn" effects still end at the early cleanup step.
- **Rejected**: The early cleanup step, as for "until end of turn": CR 514.2
  names only "until end of turn" and "this turn" effects, and a duration naming
  a turn's end lasts as stated (CR 611.2a) while that turn has phases to take.
- **Site**: `Parun.Engine.Expiry.endsAt`'s `turnEnding`, proved by the
  scenario `reckless-impulse-s-permission-outlasts-the-early-cleanup-step-of-a-reversed-turn`.
- **Issue**: #8635.
