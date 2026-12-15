# Whether a copy's kept targets trigger Psychic Battle

- **Question**: Psychic Battle triggers "whenever a player chooses one or more
  targets". Twincast copies a Lightning Bolt and its controller keeps the
  copy's target. Did that player choose targets?
- **Rules**: CR 707.10c, 115.1, 601.2c, 603.2; CR of 2026-11-06. Rule
  707.10c puts the copy on the stack "once the player has decided what the
  copy's targets will be"; no ruling addresses copies.
- **Decision**: Yes. Deciding the copy's targets, changed or kept, is
  choosing them, as CR 115.1 declares targets while putting the object on the
  stack. Psychic Battle reads every object or player becoming a target
  (`GameEvent.BecameTarget`), and a copy's targets become its targets.
- **Rejected**: Triggering only on a changed target, which needs a second
  notion of "chose" beside "became a target" that the card's text does not
  draw; and never triggering on a copy, which ignores rule 707.10c's decision.
- **Site**: `Parun.Engine.Resolve.Arms.Objects`'s copy arm, recording the
  copy's targets through `Event.becameTarget`, proved by the scenario
  `cr-707-10c-603-2-psychic-battle-triggers-on-a-copy-s-kept-targets`.
- **Issue**: #13144.
