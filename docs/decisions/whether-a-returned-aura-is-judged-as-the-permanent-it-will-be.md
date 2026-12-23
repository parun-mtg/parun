# Whether a returned Aura is judged as the permanent it will be

- **Question**: With Dan Lewis and Mycosynth Lattice out, every Aura alice
  controls is an Equipment too, and can be attached only to a creature.
  Replenish returns Gift of Paradise, which in the graveyard is no Equipment.
  Is she offered her noncreature lands?
- **Rules**: CR 303.4d, 303.4f, 303.4g, 303.4i, 301.5, 614.12; CR of
  2026-11-06. No ruling found says.
- **Decision**: No. What it may enchant is judged as it would exist on the
  battlefield under the player it enters under, so with no creature land it
  stays in the graveyard. CR 303.4f has the choice made "as the Aura enters"
  and names "any other applicable effects". An Aura token (CR 303.4i) and an
  Aura entering as a copy are judged that way already.
- **Rejected**: Judging the card in the zone it is leaving, since neither effect
  reaches it there. It would enter on a land and fall off at the next
  state-based action check, its enters abilities triggering, where the same
  Aura as a token is never created.
- **Site**: `Parun.Engine.Attach.enteringUnder`, proved by the scenarios
  `cr-303-4g-gift-of-paradise-that-would-be-an-equipment-has-no-land-to-enchant`,
  its `--control`, and
  `cr-303-4g-holy-strength-that-would-be-a-creature-has-nothing-to-enchant`.
- **Issue**: #15068.
