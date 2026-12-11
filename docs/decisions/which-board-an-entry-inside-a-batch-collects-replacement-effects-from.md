# Which board an entry inside a batch collects replacement effects from

- **Question**: When an entry is contained in a CR 608.2f batch, does its CR
  616.1 loop collect from the board as it was before the batch, or from the
  live board?
- **Rules**: CR 608.2f, 614.12, 616.1g; CR of 2026-11-06.
- **Decision**: The live board. The entering object is not on the pre-batch
  board, and a contained event keeps its own footing.
- **Rejected**: The pre-batch board that the batch's other members are judged
  against. CR 616.1g speaks only to the order the two events' effects are
  chosen in, not to which board each collects from.
- **Site**: `Parun.Engine.Event.Core.runEntry`, proved by the scenario "CR 614.12
  a Clone reanimated by a sweep collects its own copy effect from the live
  board".
- **Issue**: none.
