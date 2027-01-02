# Whether a Role can enter attached to a creature token made beside it

- **Question**: The Companion of the Wilds creates "a Food token, a 1/1 black
  Rat creature token [...], and a Royal role token attached to a creature you
  control". May the Royal enter attached to that Rat?
- **Rules**: CR 303.4f, 303.4i, 608.2f, 701.7a; Wurmcoil Engine's ruling of
  2011-01-01 (two kinds under one "create" enter at the same time); CR of
  2026-11-06.
- **Decision**: No. One "create" is one creation, so the Rat isn't on the
  battlefield as the Royal's host is chosen. With no other creature the Royal
  isn't created, and the Food and the Rat are.
- **Rejected**: Creating the three in the order written, the Rat then being a
  creature its controller controls
  (docs/decisions/whether-two-create-instructions-joined-by-and-are-one-creation.md
  reads only a repeated "create" so).
- **Site**: the card's data, which chooses the host ahead of its one `Create`,
  and `Parun.Engine.Event.Create.createTokens`; proved by the scenario
  `companion/the-companion-of-the-wilds-killed-before-its-trigger-makes-a-food-and-a-rat-and-no-role`.
- **Issue**: #16905.
