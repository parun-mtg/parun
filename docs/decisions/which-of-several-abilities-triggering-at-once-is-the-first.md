# Which of several abilities triggering at once is the first

- **Question**: The Cosplayzer's copy has "The first time each turn an ability
  of this creature is activated or triggered, copy it". One event can trigger
  two of its abilities, neither before the other. Which is copied?
- **Rules**: CR 603.2, 603.2c, 603.3b; CR of 2026-11-06.
- **Decision**: Both. Each triggered the first time one did, and the ability
  triggers once for each (CR 603.2c).
- **Rejected**: One of them. CR 603.3b orders them only as they are put on the
  stack, after they triggered, so the engine would be choosing for the player.
- **Site**: `Parun.Engine.Event.Match.usedMoment`, proved by
  `data/scenarios/the-cosplayzer-copies-each-of-two-abilities-that-trigger-at-once.json`.
- **Issue**: #16851.
