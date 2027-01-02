# Which opponent defeats a Control Point

- **Question**: The battle type Control Point (Occupation of Kulrath, Occupation
  of Llanowar) says "When an opponent defeats it, exile it, then return it to the
  battlefield under their control." Who defeats it, and what if several opponents
  do at once, or none does?
- **Rules**: CR 120.3h, 310.6, 310.7, 510.2, 704.5v, 704.5w; CR of 2026-11-06. No
  rule covers Control Points.
- **Decision**: The player who removes the last defense counter, or who controls
  a source whose damage does. Where several opponents' sources deal that damage at
  once, the battle's controller chooses one of them as the ability resolves. Where
  no opponent's does, nothing triggers, and the battle goes to its owner's
  graveyard as a battle other than a Siege. While the ability waits on the stack,
  the battle stays on the battlefield as a Siege does.
- **Rejected**: The opponent whose damage was the greatest, or the active one: no
  text ranks them. Each of them, which one battle can't serve. Burying the battle
  while its ability waits, which would leave nothing to exile.
- **Site**: `Parun.Engine.Battle.controlPointDefeat` and `defeated`,
  `Parun.Engine.Event.Binding.counterTakers`
  (`data/scenarios/battle/a-control-point-two-opponents-defeat-at-once-returns-under-the-one-its-controller-chooses.json`,
  `a-control-point-its-own-controller-defeats-goes-to-the-graveyard.json`,
  `an-opponent-removing-a-control-point-s-counters-defeats-it.json`).
- **Issue**: #16840.
