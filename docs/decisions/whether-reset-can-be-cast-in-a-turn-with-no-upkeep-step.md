# Whether Reset can be cast in a turn with no upkeep step

- **Question**: Reset may be cast "only during an opponent's turn after their
  upkeep step". Eon Hub has that player skip the step. Is the rest of the turn
  after it?
- **Rules**: CR 503.2, 500.11, 614.10; Eon Hub's rulings of 2004-12-01; CR of
  2026-11-06.
- **Decision**: No, Reset can't be cast that turn. CR 503.2 opens the window
  when the first upkeep step ends, and a skipped step is proceeded past "as
  though it didn't exist" (CR 500.11), so none ends. `Parun.Engine.Turn`'s
  `afterCombat` answers "only after combat" the same way in a turn with no
  combat phase.
- **Rejected**: From the point the step would have ended, which times the window
  by a step that never happened and, in a turn Topsy Turvy reversed, by one
  still to come.
- **Site**: `data/cards/reset.json`'s count of upkeep steps begun, proved by
  `data/scenarios/reset-cannot-be-cast-in-a-turn-whose-upkeep-step-is-skipped.json`.
- **Issue**: #15707.
