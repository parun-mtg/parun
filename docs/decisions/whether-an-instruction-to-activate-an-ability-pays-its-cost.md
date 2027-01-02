# Whether an instruction to activate an ability pays its cost

- **Question**: The Kinnan Hirer's "{5}{G}{U}: Activate the {5}{G}{U} ability of
  each creature named Kinnan, Bonder Prodigy you control" names abilities and
  says nothing of their costs. Does its controller pay each again? Which ability
  is meant where a Kinnan has two with that cost (one lent by Agatha's Soul
  Cauldron), and what of a Kinnan whose ability can't be activated?
- **Rules**: CR 118.9, 118.9d, 601.2f, 602.2, 602.2a, 602.2b, 608.2d, 609.3 (CR
  of 2026-11-06); the card has no rulings.
- **Decision**: No. Each is activated as though without paying its cost: {0} in
  its place, as CR 118.9's alternative cost would be, so an increase
  (Suppression Field) is still paid. Everything else about an activation stands:
  the ability goes on the stack from that Kinnan under the Hirer's controller,
  who orders the activations and makes each one's choices, and it is seen as
  activated. Of several abilities with that cost on one Kinnan the controller
  picks one as it is reached. One that can't be activated is skipped.
- **Rejected**: Paying each cost in full, CR 602.2b's letter. The ability would
  then do nothing its controller could not do by activating each Kinnan for the
  same mana, at seven mana more.
- **Site**: `Parun.Engine.Resolve.Arms.Damage.activateWithoutPaying`. Proved by
  the scenarios `the-kinnan-hirer-*`.
- **Issue**: #16835.
