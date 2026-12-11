# Whether infect and toxic from one source give poison once

- **Question**: CR 120.3b and 702.164c each give poison counters for one source's
  damage to a player. Tainted Strike on a toxic creature gives both. Is that one
  placement of the sum, or two?
- **Rules**: CR 120.3b, 120.3g, 702.164c, 616.1; CR of 2026-11-06.
- **Decision**: One placement of the sum.
- **Rejected**: Two placements, a CR 616.1 loop each, which under an opponent's
  Vorinclex, Monstrous Raider halves 3 infect and 1 toxic to 1 rather than 2.
  Neither rule says.
- **Site**: `Parun.Engine.Damage`'s `counterResults`. `Parun.DamageSpec`'s "CR
  120.3b/120.3g infect and toxic stack: poison is amount plus N, and no life is
  lost" proves the sum, and "CR 120.3b/120.3g infect and toxic poison is one
  placement: Vorinclex halves the sum" the one placement.
- **Issue**: none.
