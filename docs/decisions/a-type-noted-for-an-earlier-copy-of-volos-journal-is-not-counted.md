# A type noted for an earlier copy of Volo's Journal is not counted

- **Question**: Volo, Itinerant Scholar counts "each creature type noted for
  target permanent you control named Volo's Journal". A Mirage Mirror that
  copied one Journal, noted Elf and reverted then copies another. Is Elf still
  noted for it?
- **Rules**: CR 607.2e, 607.5, 707.2; CR of 2026-11-06. CR 607.5 keeps each
  acquired Journal ability to its own notes, but Volo's ability is on another
  object and linked to neither, and Volo's rulings are silent.
- **Decision**: No. Volo counts what the target's current Journal ability
  reads as noted, so the two never disagree on which types have been noted.
- **Rejected**: Every type ever noted for the permanent, which has Volo count
  a type the Journal itself, bound by CR 607.5, says has not been noted.
- **Site**: `Parun.Engine.Quantity`'s `ChosenSubtypes` arm. The scenario
  `volo-itinerant-scholar-counts-no-type-chosen-before-its-permanent-copied-the-journal`
  proves the forced half: a type chosen for another ability is not counted.
- **Issue**: #14427.
