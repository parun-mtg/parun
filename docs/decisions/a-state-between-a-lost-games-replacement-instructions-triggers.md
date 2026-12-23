# A state between a lost game's replacement instructions triggers

- **Question**: Lich's Mirror replaces a loss with a shuffle, then a draw, then
  a life total. When a state-based action check meets the loss, does a state
  true only between two of those instructions (an empty hand, for Veiled
  Crocodile) trigger a state trigger?
- **Rules**: CR 603.8, 704.3, 614.1a; CR of 2026-11-06. CR 603.8 triggers "as
  soon as the game state matches". CR 704.3 performs the check's actions
  "simultaneously as a single event", and says nothing of what replaces one.
  Veiled Crocodile's ruling of 2004-10-04 speaks of a moment within the
  resolution of a spell or ability, which this is not.
- **Decision**: It triggers. The replacement's instructions are followed in the
  order written, as a resolving spell's are, so the board between two of them
  stands, whether the loss came from a check or from an effect.
- **Rejected**: Reading the whole reset as an instant of the check's one event,
  so that only the board after it counts. The draws would then follow the
  shuffle in an event with no order in it, and the same reset would wake the
  Crocodile when an effect's loss set it off and not when a check's did.
- **Site**: `Parun.Engine.Sba.checkOnce` and
  `Parun.Engine.Event.Trigger.holdBoard`, through
  `Scratch.bracketsAroundReplacement`, proved by the scenario
  `cr-603-8-lich-s-mirror-empties-a-hand-and-wakes-veiled-crocodile`.
- **Issue**: #15048.
