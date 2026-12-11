# Which board a roll's trigger is checked against

- **Question**: Grave Endeavor's d10s come up 2 and 5; Wall of Fortune
  rerolls the 2, then Brazen Dwarf is sacrificed to Ashnod's Altar to pay for
  Monitor Monitor's reroll of the 5. Against which board is each roll's
  "whenever you roll one or more dice" checked (CR 603.10)?
- **Rules**: CR 603.2, 603.10, 706.2, 706.2b; Pippa, Duchess of Dice's ruling
  (a reroll is a roll); CR of 2026-11-06.
- **Decision**: Each event at the moment its number is fixed. A reroll's is
  the board its dice came up on, so the Wall's reroll triggers the Dwarf. The
  roll's own reads its final result, after every modifier ("Which result a
  reroll's trigger reads"), so it is checked once they have applied, and
  neither it nor the Monitor's reroll triggers the Dwarf.
- **Rejected**: Checking the roll against the board its dice came up on: its
  event carries a result that board never saw, and would split one event
  across two moments.
- **Site**: `Parun.Engine.Resolve.Effect.throwSettled`'s `recordRerolls` and
  `Parun.Engine.Resolve.Arms.Damage`'s RollDie arm, proved by the scenarios
  `cr-603-10-a-reroll-triggers-a-brazen-dwarf-sacrificed-for-a-later-reroll`
  and
  `cr-603-10-ricochet-s-first-roll-triggers-a-brazen-dwarf-sacrificed-for-its-tie-reroll`.
- **Issue**: none.
