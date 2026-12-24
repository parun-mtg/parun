# Whether Enduring Angel replaces both teammates' losses

- **Question**: In Two-Headed Giant alice and bob's team at 6 is dealt 4 each by
  Flame Rift, and alice controls Enduring Angel, "If your life total would be
  reduced to 0 or less, instead ... your life total becomes 3." CR 810.9 makes
  the losses two. Does the Angel replace both, or one player's?
- **Rules**: CR 120.4d, 614.5, 614.6, 805.6, 810.9, 810.9a, 810.9c; CR of
  2026-11-06.
- **Decision**: Both. "Your life total" is the team's (CR 810.9a), the event's
  results are judged together (CR 120.4d), and what the Angel replaces is that
  total's reduction. Neither loss happens (CR 614.6), a teammate's settled first
  included; the total becomes 3 from 6, so alice alone loses 3 (CR 810.9c). It
  applies once (CR 614.5). Where each teammate controls an Angel, whoever settles
  first picks between them (CR 616.1), and the active team names who that is
  (CR 805.6).
- **Rejected**: One player's loss, the other's standing: bob loses 4, the team is at
  2, and alice gains 1. The effect would then replace part of the reduction it
  asks about and leave the rest to happen.
- **Site**: `Parun.Engine.Event.Propose.settleLosses`, through
  `Parun.Engine.Replacement.replacesReduction`, proved by the scenarios
  `cr-614-5-enduring-angel-replaces-both-teammates-loss-once`, its `--bob` twin,
  `cr-810-9a-enduring-angel-replaces-a-teammate-s-loss-already-settled` and
  `cr-805-6-the-active-team-names-which-teammate-picks-between-their-enduring-angels`.
- **Issue**: #15758.
