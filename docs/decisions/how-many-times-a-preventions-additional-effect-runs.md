# How many times a prevention's additional effect runs

- **Question**: One application of a shield stops damage from two sources at once.
  Divine Deflection's "deals that much damage" names no source. Does it throw one
  lot or one per source?
- **Rules**: CR 615.5, 615.7, 615.13; CR of 2026-11-06.
- **Decision**: Once per source the application covered, with that source's share,
  for every rider. A shield spanning a 2 and a 1 throws a 2 and a 1, so an enrage
  target triggers twice. The CR 615.13 trigger still fires once for the
  application. Comeuppance's "that creature" needs the split, and it is one rule
  for all riders. Owner's reading, PR `#4738`. A rider naming the damaged
  recipient (Vigor's "that creature") also runs once per recipient, with its own
  share: the wording forces it, so it is no second reading of this question.
- **Rejected**: One summed lot, which leaves Comeuppance nothing to aim at. One lot
  where the rider reads no source, which fits CR 615.7's "the number of events or
  sources ... doesn't matter" but gives two riders of one shape different counts;
  the 2026-11-04 audit preferred it, moderate confidence. No ruling picks one.
- **Site**: `Parun.Engine.Resolve.Effect.runPreventionRider`, proved by
  `Parun.DamageReplacementSpec`'s Divine Deflection case.
- **Issue**: #2287.
