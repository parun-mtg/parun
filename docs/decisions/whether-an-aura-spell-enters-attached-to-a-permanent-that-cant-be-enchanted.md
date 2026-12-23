# Whether an Aura spell enters attached to a permanent that can't be enchanted

- **Question**: Gift of Paradise is cast on a Forest, and Consecrate Land
  ("can't be enchanted by other Auras") reaches that Forest first. Does Gift of
  Paradise enter and then go to the graveyard, its enters ability triggering,
  or never enter?
- **Rules**: CR 303.4i, 608.3e, 608.3c, 608.2b, 101.2, 303.4c, 704.5m, 702.103e;
  CR of 2026-11-06. No ruling on Consecrate Land, Guardian Beast or Gift of
  Paradise says.
- **Decision**: It never enters. The Forest is a legal target, so the spell
  resolves; the Aura can't legally enchant it, so it is put into its owner's
  graveyard instead of entering (CR 303.4i), the "can't" beating CR 608.3c's
  instruction (CR 101.2). A bestowed spell goes there too: its target is legal,
  so CR 702.103e does not end the bestowed state, and CR 702.103f speaks of an
  Aura already on the battlefield.
- **Rejected**: Entering attached under CR 608.3c, for CR 704.5m to bury, since
  CR 303.4i speaks of "an effect" putting the Aura there. That rule names the
  stack as a zone the Aura may come from, and no other rule has an Aura arrive
  on a permanent it can't enchant.
- **Site**: `Parun.Engine.Stack.resolveCardBacked`. Proved by the scenarios
  `cr-303-4i-an-aura-spell-whose-land-consecrate-land-reached-first-never-enters`
  and
  `cr-303-4i-a-bestowed-spell-whose-dryad-arbor-consecrate-land-reached-first-never-enters`.
- **Issue**: #14812.
