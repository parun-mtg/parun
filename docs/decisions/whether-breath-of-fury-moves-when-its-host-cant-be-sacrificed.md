# Whether Breath of Fury moves when its host can't be sacrificed

- **Question**: Breath of Fury's "sacrifice it and attach this Aura to a
  creature you control. If you do, ..." triggers for a creature token The
  Master, Multiplied keeps from being sacrificed. Does the Aura still move?
- **Rules**: CR 101.2, 101.3, 118.3, 118.12; Breath of Fury's ruling of
  2005-10-01; CR of 2026-11-06.
- **Decision**: Yes, to another creature you control, and the "if you do"
  does not apply. CR 101.3 ignores only the impossible part, as the ruling
  does for the other half: with no creature to attach to, the enchanted
  creature is sacrificed all the same and nothing untaps.
- **Rejected**: Neither half happening, the pair being CR 118.12's cost and CR
  118.3 forbidding one paid in part. The ruling's sacrifice without an attach
  is already such a part.
- **Site**: `data/cards/breath-of-fury.json`'s second and third clauses.
  Proved by
  `data/scenarios/breath-of-fury-adds-no-combat-for-a-token-the-master-keeps.json`.
- **Issue**: #14219.
