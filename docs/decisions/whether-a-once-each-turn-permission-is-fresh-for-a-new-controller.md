# Whether a once-each-turn permission is fresh for a new controller

- **Question**: alice casts a spell for {0} with As Foretold, whose permission
  is "Once each turn, you may". Another player gains control of it that turn
  (Donate). May that player use it too before the turn ends?
- **Rules**: CR 601.3, 118.9, 602.5b, 603.2h; CR of 2026-11-06.
- **Decision**: No. The one use belongs to the permanent's permission, whoever
  controls it, so the new controller waits for the next turn. Permissions to
  cast from a zone (Assemble the Players) and die-roll modifiers limited the
  same way read alike.
- **Rejected**: A count for each controller, reading "you may" as each
  player's own, as CR 603.2h counts a trigger's "Do this only once each turn".
  That rule covers triggered abilities alone and says so in terms of the
  source's controller. CR 602.5b, on activated abilities, is the nearer
  parallel, a limit on what a player may choose to do: it "continues to apply
  to that object even if its controller changes". Assemble the Players' ruling
  (2024-02-02) also gives each permanent "a different casting permission that
  may be used once each turn".
- **Site**: `Parun.Types.PermissionLimit.OnceEachTurn`, kept by
  `Parun.Engine.PlayerEffect.freeCastBudget` and `unspentPermission`; proved by
  the scenario
  `as-foretold-used-by-one-player-is-spent-for-the-next-that-turn`.
- **Issue**: #14767.
