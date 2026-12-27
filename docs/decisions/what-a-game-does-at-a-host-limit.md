# What a game does at a host limit

- **Question**: A loop with an optional action never ends by itself (CR
  104.4b), and nothing in the CR bounds how large a board may grow or how
  often a shortcut repeats its loop (CR 733.2a). What happens once a game holds
  as many objects as its host allows (`Parun.Types.Limits`), and at the most
  repeats it allows?
- **Rules**: CR 104.4b, 117.1, 733.1b, 733.2a; CR of 2026-11-06.
- **Decision**: A player with priority is offered only Pass until the game
  holds fewer objects. Nothing already begun is stopped: a spell or ability
  resolves, triggers trigger and state-based actions are checked, so the game
  may overshoot the limit by what one action sets off. Conceding (CR 104.3a)
  and every choice outside the priority menu, combat's included, stay open.
  A shortcut repeats a pass up to the repeat limit, 100 unless the host says
  otherwise, and can be proposed again from where it ends. A count the loop
  can't reach, the object limit being one reason, is asked again with the most
  it can.
  Everyone passing until the stack is empty goes on for as many rounds of
  passes, and can likewise be proposed again.
- **Rejected**: (a) Ending the game, as a draw or with no result, at the
  limit: the players' game is taken from them where refusing one action would
  do. (b) Stopping an action, a resolution or a state-based action check
  halfway: it leaves a state no rule describes. (c) Refusing only actions that
  could add objects: which ones can is the open half's to say, and no
  classification answers it today. (d) Doing fewer repeats than asked without
  saying so: the count is the player's choice.
- **Site**: `Parun.Engine.Limit.offered`, read by
  `Parun.Engine.Engine.priorityDecision`; proved by `Parun.LimitSpec`'s "a
  player at the object limit is offered only Pass, so a loop they would repeat
  forever stops there". The repeat limit is `Parun.Engine.Shortcut.mostRepeats`,
  proved by `Parun.ShortcutSpec`.
- **Issue**: #9339, #878, #16285.
