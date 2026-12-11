# Whether a skipped ending phase removes marked damage

- **Question**: CR 614.10a takes a skipped cleanup step's actions with it, but the
  turn still ends. Does marked damage come off?
- **Rules**: CR 120.6, 500.11, 514.2, 611.2a, 614.10a; CR of 2026-11-06.
- **Decision**: Yes, with the durations, as one action. A 5/4 (pumped 2/1) with 3
  damage survives as a 2/1 with no damage.
- **Rejected**: Durations end and damage stays, so the 2/1 dies to CR 704.5g. The
  2026-11-04 audit preferred this, moderate confidence, on CR 120.6's and CR
  614.10a's words.
- **Site**: `Parun.Engine.Engine.cleanupSecondAction`, proved on Synthetic Curfew
  Bell by the scenario
  `cr-514-2-a-pumped-creature-with-damage-marked-on-it-neither-dies-to-its-own-shrinking`.
- **Issue**: #491.
