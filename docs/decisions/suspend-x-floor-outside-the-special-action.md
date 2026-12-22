# Suspend X's floor outside the special action

- **Question**: The Face of Boe casts Roiling Horror ("Suspend X—{X}{B}{B}{B}.
  X can't be 0.") for its suspend cost. May the caster announce X = 0?
- **Rules**: CR 107.3a, 101.1, 118.9; CR of 2026-11-06. The Face of Boe's and
  Roiling Horror's rulings say nothing of it.
- **Decision**: No. "Its suspend cost" carries the limit printed on that cost's
  X, so the cheapest cast is X = 1.
- **Rejected**: Reading "X can't be 0" as a limit on the suspend special action
  alone, which lets {B}{B}{B} cast the card.
- **Site**: `Parun.Engine.Resolve.Effect.offerCastOnce` (`suspendPriced`),
  proved by the scenarios `the-face-of-boe-casts-roiling-horror-with-x-one` and
  its `-control`.
- **Issue**: #14122.
