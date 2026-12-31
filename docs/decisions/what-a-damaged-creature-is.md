# What a damaged creature is

- **Question**: Case of the Market Melee is solved while "three or more creatures
  are damaged". Which are?
- **Rules**: CR 120.3d, 120.3e, 120.6; CR of 2026-11-06, which uses the word of no
  state. Scryfall lists no rulings for the card, which is digital-only.
- **Decision**: Those with damage marked on them now, whenever it was dealt. The
  Case keeps damage through cleanup steps, so a creature damaged on an earlier
  turn is still damaged.
- **Rejected**: Those dealt damage this turn, which would leave out what the
  Case's own second ability keeps, and count a creature healed or regenerated
  since, or dealt damage by a source with wither, which marks none.
- **Site**: `Parun.Types.Measure.MarkedDamage`, proved by the scenario
  `case-of-the-market-melee-solves-on-damage-kept-from-earlier-turns-then-divides-by-attackers`.
- **Issue**: #16685.
