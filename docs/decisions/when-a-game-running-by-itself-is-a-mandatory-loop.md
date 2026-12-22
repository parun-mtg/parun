# When a game running by itself is a mandatory loop

- **Question**: A loop of mandatory actions is a draw (CR 104.4b), but no
  engine can recognise every loop, and the CR gives no measure. How far must a
  game run with nobody deciding anything before it is called one, and does
  being asked for an order the rules require count as deciding?
- **Rules**: CR 104.4b, 733.4, 603.3b, 613.7m; CR of 2026-11-06.
- **Decision**: What is measured is repetition: the length of a chain of
  resolutions each leading to the next, how often one phase or step has begun,
  and how many state-based action passes ran in a row. At 1000 of any, since a
  player was last asked anything, the game is a draw. A question that only asks
  for a required order, of triggers (`Prompt.OrderTriggers`) or of timestamps
  (`Prompt.OrderTimestamps`), restarts that measure but not a second one, whose
  limit is 5000. Any other question restarts both.
- **Rejected**: (a) Counting events, objects or resolutions: one effect making
  a thousand tokens repeats nothing, and a thousand triggers put on the stack
  together run out. (b) Treating a required order as an optional action: the
  loop then never ends, though no answer can stop it. (c) Treating it as no
  question at all: an order can decide whether a loop goes on, so the player
  gets longer to find the one that ends it. (d) Comparing whole game states: a
  loop that makes something each time never repeats one.
- **Site**: `Parun.Engine.LoopTally`, read by
  `Parun.Engine.Departure.checkMandatoryLoop` and restarted by
  `Parun.Engine.Game.choose`; proved by `Parun.GameSpec`'s "a mandatory loop
  (CR 104.4b)" group.
- **Issue**: #14824, #14737.
