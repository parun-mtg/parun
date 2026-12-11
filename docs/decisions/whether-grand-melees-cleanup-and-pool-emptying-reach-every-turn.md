# Whether Grand Melee's cleanup and pool emptying reach every turn

- **Question**: CR 514.2 removes damage from "all permanents" and ends "until
  end of turn" effects, and CR 500.5 empties every player's pool, as one
  marker's step ends while other turns run (CR 807.4b). Do they reach the
  other turns' permanents and players?
- **Rules**: CR 500.5, 514.2, 807.4b; CR of 2026-11-06.
- **Decision**: Yes, literally all.
- **Rejected**: Scoping them to the ending turn's marker: scoping "until end
  of turn" while damage stays global brings back the shrinking kill a
  cleanup otherwise prevents (a pumped creature's damage outliving its pump).
- **Site**: `Parun.Engine.Engine.cleanupSecondAction` and `endStep`. No test
  reaches it.
- **Issue**: #6117.
