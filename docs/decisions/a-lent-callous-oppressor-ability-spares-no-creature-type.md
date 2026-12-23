# A lent Callous Oppressor ability spares no creature type

- **Question**: Agatha's Soul Cauldron lends a creature Callous Oppressor's
  "gain control of target creature that isn't of the chosen type". No type was
  chosen for it. Is every creature a legal target, or none?
- **Rules**: CR 607.5a, 115.1; CR of 2026-11-06. The choice is undefined, and
  "that part of the ability won't do anything". No ruling on the card or its
  lenders says which part that is.
- **Decision**: Every creature. The part referring to the choice is the
  restriction, which excludes nothing: no creature is of an undefined type.
  By the same reading nothing is "of the chosen color", so Pentarch
  Paladin's lent ability has no legal target.
- **Rejected**: No legal target, which has the undefined part stop the whole
  ability.
- **Site**: `Parun.Engine.Filter`'s `HasChosenSubtype` arm under `Not`. The
  scenario
  `adaptive-automaton-lent-callous-oppressor-s-ability-steals-a-creature-of-its-own-chosen-type`
  proves it.
- **Issue**: #14877.
