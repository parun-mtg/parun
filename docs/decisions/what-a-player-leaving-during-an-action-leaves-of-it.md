# What a player leaving during an action leaves of it

- **Question**: A player concedes while an instruction of a resolving spell, a
  turn-based action, a state-based action check or the casting of a spell waits
  on a choice, theirs or another's. What becomes of that action?
- **Rules**: CR 104.3a, 608.2c, 800.4a, 800.4g, 800.4h; CR of 2026-11-06. No
  ruling covers it.
- **Decision**: The player leaves at once, and the action is taken from its
  start without them. Every choice made in it so far stands, as does every
  random result, for as long as it can still be made; from the first that
  can't, the players are asked again. Actions before it, earlier instructions
  of the same spell among them, are not taken again.
- **Rejected**: Finishing the action around the empty seat: what it offers and
  whom it asks were read off a board with them on it. Reversing a cast (CR
  734.1): nothing about it need be illegal. Leaving once the action ends: CR
  104.3a says immediately.
- **Site**: `Parun.Engine.Restart.scoped`. Proved by `Parun.RestartSpec`'s
  "a choice made before another player leaves stands".
- **Issue**: #9646.
