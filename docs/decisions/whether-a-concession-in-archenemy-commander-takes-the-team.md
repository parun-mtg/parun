# Whether a concession in Archenemy Commander takes the team

- **Question**: Alice is the archenemy; Bob and Carol share a life total. Bob
  concedes. Does Carol leave and lose with him, as a Two-Headed Giant teammate
  would, or play on?
- **Rules**: CR 904.13b, 904.13c, 810.8a, 810.8b, 810.8c, 104.2c, 104.3a,
  104.3g; CR of 2026-11-06.
- **Decision**: Carol plays on. CR 904.13b borrows CR 810.8 and 810.9 for "the
  use of a shared life total", so of CR 810.8 it takes CR 810.8c, the team at 0
  life losing together. Conceding uses no life total: Bob alone leaves (CR
  104.3a), and the team loses once all of it has (CR 104.3g).
- **Rejected**: CR 810.8b taking the team, on the ground that CR 904.13b names
  the whole of CR 810.8. That would bring in CR 810.8a too, under which one
  member's loss is the team's, and CR 904.13c has a member lose alone to poison.
- **Site**: `Parun.Engine.Departure.teamFallsWith`, proved by the scenario
  `archenemy/cr-904-13b-a-conceding-opponents-teammate-plays-on`.
- **Issue**: #15182.
