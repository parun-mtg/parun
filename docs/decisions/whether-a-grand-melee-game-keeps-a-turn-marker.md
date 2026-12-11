# Whether a Grand Melee game keeps a turn marker

- **Question**: CR 807.4a gives one turn marker for each full four players, so
  fewer than four players have none. Does a game below four players stop?
- **Rules**: CR 807.4, 807.4a, 807.4e, 807.4g; CR of 2026-11-06.
- **Decision**: No. At least one marker remains: the count is never below one,
  and the last marker is never removed.
- **Rejected**: No markers, which leaves nobody able to begin a turn and a game
  that can't end.
- **Site**: `Parun.Engine.GrandMelee.markersFor` and `remove`.
  `Parun.GrandMeleeSpec`'s "CR 807.4a fewer than four players keep one
  marker".
- **Issue**: #3003.
