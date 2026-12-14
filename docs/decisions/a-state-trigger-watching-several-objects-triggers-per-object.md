# A state trigger watching several objects triggers per object

- **Question**: Bomb Squad's "Whenever a creature has four or more fuse
  counters on it" is a state trigger over every creature. When two creatures
  meet it at once, or a second meets it while the first one's instance waits on
  the stack, does the ability trigger once for each, or once in all until that
  instance leaves the stack?
- **Rules**: CR 603.8, 603.2, 603.3b; CR of 2026-11-06. CR 603.8 holds back
  "the ability" until its instance leaves the stack, written for a condition
  about one state. Bomb Squad's rulings settle two Bomb Squads (each triggers)
  and say nothing of two creatures.
- **Decision**: Once for each creature meeting the state, each instance bound
  to its creature. An instance holds back only its own creature: the same
  creature cannot trigger it again until that instance leaves the stack.
- **Rejected**: One instance for the whole board, which would need the engine
  to pick which creature it names (a player's choice it may not make) and makes
  "a creature" the only bystander condition not read per object, against every
  event trigger's "whenever a creature".
- **Site**: `Parun.Engine.Event.Trigger.stateTriggersOn`'s `meeting` and
  `instancesOnStack`, proved by the scenarios
  `cr-603-8-bomb-squad-triggers-once-for-each-creature-meeting-its-state`
  (two at once) and
  `cr-603-8-bomb-squad-triggers-for-a-second-creature-while-the-firsts-instance-waits`
  (one while the other's instance waits).
- **Issue**: #12999.
