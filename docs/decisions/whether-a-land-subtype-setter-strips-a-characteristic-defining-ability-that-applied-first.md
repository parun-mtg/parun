# Whether a land-subtype setter strips a characteristic-defining ability that applied first

- **Question**: CR 305.7 takes a land's rules-text abilities when an effect
  sets its subtype, in layer 4. A characteristic-defining ability of that land
  also applying in layer 4 has already applied (CR 613.3). Does its effect
  stay?
- **Rules**: CR 305.7, 604.3a, 613.3, 613.6, 613.8a; CR of 2026-11-06. No
  ruling on Stonework Packbeast, Ashaya, Soul of the Wild or Blood Moon covers
  it.
- **Decision**: It stays: the effect had started applying before the ability
  was removed, the reading CR 613.6 gives an effect spanning layers and the
  engine already gives an ability a setter depends on (Ashaya's). An
  Ashaya-made Stonework Packbeast under Blood Moon stays a Cleric, Rogue,
  Warrior and Wizard, and loses its mana ability.
- **Rejected**: Dropping it with the land's other rules text: CR 613.3 orders
  the CDA ahead of the setter, and CR 613.8a(c) rules out a dependency that
  could reorder them, so removal would undo an effect already applied in
  that layer, which nothing in CR 613 does.
- **Site**: `Parun.Engine.Projection.projectDecidingFrom`'s `tier`, proved by
  the scenario
  `blood-moon-leaves-an-ashaya-made-stonework-packbeast-its-party-types`.
- **Issue**: #10242.
