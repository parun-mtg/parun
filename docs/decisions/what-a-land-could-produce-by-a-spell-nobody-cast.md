# What a land could produce by a spell nobody cast

- **Question**: Molten-Core Maestro triggers on a spell and adds {R} "if five or
  more mana was spent to cast that spell". Made a land by Ashaya, Soul of the
  Wild, with no such spell cast, what could it produce?
- **Rules**: CR 106.7, 603.4, 608.2c; CR of 2026-11-06. CR 106.7 asks what the
  ability would produce "if the ability were to resolve at that time". It does
  not say what triggered it.
- **Decision**: Any spell that could trigger the ability counts, so a test of
  that spell is taken as met: the Maestro could produce {R}. Whatever else the
  same "if" asks is read off the board.
- **Rejected**: Reading the missing spell as having had no mana spent on it, so
  that the test fails. The ability resolves only once some spell has triggered
  it, and an event's amounts are already read at more than none (Raphael, Ninja
  Destroyer). Reading the last spell its controller cast: the answer would turn
  on a spell with no tie to the ability.
- **Site**: `Parun.Engine.Condition.assumingMet`, asked by
  `Parun.Engine.Production.producingRoutesOfGiven`, proved by the scenario
  `reflecting-pool-taps-for-red-beside-molten-core-maestro-made-a-land`.
- **Issue**: #14717.
