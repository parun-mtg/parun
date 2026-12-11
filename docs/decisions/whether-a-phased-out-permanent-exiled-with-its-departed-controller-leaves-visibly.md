# Whether a phased-out permanent exiled with its departed controller leaves visibly

- **Question**: CR 800.4a or 800.4c exiles a phased-out permanent (CR
  702.26n). Does a leaves-the-battlefield or put-into-exile trigger see it go?
- **Rules**: CR 702.26b, 702.26d, 702.26k, 702.26n, 800.4a, 800.4c, 903.9a;
  CR of 2026-11-06.
- **Decision**: It is exiled, but nothing triggers. The exile records only an
  arrival no trigger reads, so CR 903.9a still offers a commander back.
- **Rejected**: Recording the leave: CR 702.26b overrides rules that don't
  name phasing, and CR 702.26k says as much for the road beside it.
- **Site**: `Parun.Engine.Departure.exilePhasedOut`, proved by
  `Parun.PhasingSpec`'s "CR 702.26n a phased-out permanent its departed
  controller doesn't own is exiled at once".
- **Issue**: #2468, #6254, #6263.
