# Which stack and turn a resolving Grand Melee object names

- **Question**: An effect may name "the stack" or "the turn" (Time Stop, CR
  725.1b; Mandate of Peace, CR 725.2b), and in Grand Melee there is one of
  each per marker (CR 807.5). Which?
- **Rules**: CR 405.1, 608.2, 725.1, 725.1b, 725.2, 725.2b, 807.5, 807.5b;
  CR of 2026-11-06.
- **Decision**: The resolving object's own marker's: its stack and its turn.
- **Rejected**: Every stack, under which Time Stop exiles spells on turns it
  doesn't end. CR 807.5b keeps a spell's targets on its own stack, and this
  reading keeps its untargeted reach there too.
- **Site**: `Parun.Engine.Resolve.Arms.Counters.endTurn` and `endCombatPhase`,
  and `Parun.Engine.Resolve.Slots`' `EachSpell`, `EachAbility` and
  `EachOnStack` arms, which read `TurnRegisters.stack`.
  `Parun.GrandMeleeSpec`'s "CR 725.1b Time Stop ends only its own marker's
  turn".
- **Issue**: #6117.
