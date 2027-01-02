# Whether a departed opponent who did nothing counts as having done none

- **Question**: Simic, Value Engine asks whether more lands entered under your
  control "than an opponent had enter during their last turn". Does an opponent
  who has left the game, and for whom no land entered then, count as one with
  none?
- **Rules**: CR 800.4i; CR of 2026-11-06.
- **Decision**: No. An effect "can find the actions that were taken by a player
  who has left the game", and there is none to find, so the comparison passes
  over them. One whose lands are found is compared until their next turn would
  have begun. An opponent still in the game who did nothing counts as none.
- **Rejected**: Reading 0 for them. Once their last turn is out of reach they
  would read 0 for good, and the least of any opponent's tallies with them.
- **Site**: `Parun.Engine.Count.evaluate`'s `Scope.OverPlayers` arm. Proved by
  `data/scenarios/simic-value-engine-passes-over-an-opponent-gone-past-their-last-turn.json`.
- **Issue**: #16898.
