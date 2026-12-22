# A "still a land" artifact creature keeps its creature types

- **Question**: Stalking Stones becomes "a 3/3 Elemental artifact creature
  that's still a land". If it already has a creature type (Monk's Fist made it
  a Monk), does it keep that type? Likewise Mishra's Factory, Mishra's
  Foundry, Blinkmoth Nexus, Inkmoth Nexus and Dread Statuary.
- **Rules**: CR 205.1b; CR of 2026-11-06. No ruling on these cards reaches it.
- **Decision**: Yes. "Still a land" retains "all the object's prior card
  types, supertypes, and subtypes", creature types among them, so the new type
  is added.
- **Rejected**: Replacing them, on CR 205.1b's last sentence, whose
  "[creature type or types] artifact creature" the wording also matches. That
  sentence is for an effect that says nothing of what is kept; this one does.
- **Site**: the cards' `CreatureSubtype` modifications, `InAddition`, held by
  `Parun.CardSpec`'s `typeChangeMisset` and proved by the scenarios
  `stalking-stones-reactivated-stays-a-monk` and
  `mishras-foundry-reactivated-stays-a-monk`.
- **Issue**: #14635, after #5644.
