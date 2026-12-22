# Whether one shield counter covers two simultaneous hits

- **Question**: Two creatures deal damage at once to a permanent with one shield
  counter. Does the counter stop both hits, or one its controller picks? With
  two counters, does one come off, or both?
- **Rules**: CR 122.1c, 615.12, 615.12a, 615.13, 616.1, 101.4c; CR of 2026-11-06.
  The shield counter ruling says only that one counter comes off however many
  there are.
- **Decision**: Both hits, for one counter, asking nothing. CR 122.1c makes "a
  single prevention effect", CR 615.13 has one apply to simultaneous damage
  events, and Oathsworn Knight's nearly identical sentence has a ruling
  (2019-10-04) that it "applies once". An unpreventable hit beside a preventable
  one is dealt, the other is prevented, and one counter comes off.
- **Rejected**: One hit per counter, ordered by the controller (CR 101.4c), each
  hit being its own CR 616.1 event: it gives CR 122.1c's sentence a count the
  Knight's does not have.
- **Site**: `Parun.Engine.Replacement.shieldsApplied`, proved by the scenarios
  "one-shield-counter-prevents-both-blockers-damage" and
  "two-shield-counters-lose-one-to-two-blockers".
- **Issue**: #14625.
