# What the Fire Penguin makes of a creature

- **Question**: Curse of the Fire Penguin "consumes and confuses enchanted
  creature", and its lower half is a 6/5 creature. What is the enchanted
  creature, and which card does "return Curse of the Fire Penguin" return?
- **Rules**: CR 110.2a, 201.5a, 303.4f, 611.3a, 707.2, 710.1c; CR of
  2026-11-06. It has no rulings.
- **Decision**: A copy of the lower half while the Aura is on it: its name,
  type line, abilities, power and toughness, with the card's color and mana
  cost as for any flip card. It keeps its counters, status and other Auras.
  The lower half's ability names the Aura the half came on, as a granted
  ability names its granter, and returns it from a graveyard only.
- **Rejected**: The Aura itself becoming the creature, which leaves nothing to
  enchant. Adding to the creature's characteristics, which "consumes" denies.
  Returning any card of the name, which CR 201.5a refuses.
- CR 110.2a and 303.4f force the rest: the dead creature's controller returns
  the Aura, so controls it and chooses what it enchants.
- **Site**: `Parun.Types.CopyDomain.FlipHalf` in
  `Parun.Engine.Event.Copy.becomeCopyAs`, proved by the scenarios in
  `data/scenarios/fire-penguin/`.
- **Issue**: #16894.
