# Which timestamp the suspected designation's abilities have

- **Question**: CR 701.60c's menace and "can't block" come from the rules, so
  neither CR 613.7a nor 613.7b names their timestamp. It matters against an
  ability removal.
- **Rules**: CR 613.7a, 613.1f, 613.7b, 701.60b, 701.60c; CR of 2026-11-06.
- **Decision**: The permanent's own timestamp, for both halves.
- **Rejected**: The moment it became suspected: CR 701.60c states the abilities
  as what a suspected permanent has, and no effect creates them, so CR 613.7b has
  nothing to stamp. The MKM rulings' "It gains menace" lean this way, but say
  nothing of order.
- **Site**: `Parun.Engine.Projection.designationGathered` and
  `Parun.Engine.CombatRestriction.gathered`'s designation rows, proved by
  `data/scenarios/face-down`'s "CR 613.7f turning face down restamps the
  permanent after a removal that had wiped its grant" and its face-up twin.
- **Issue**: PR #1607.
