# How many times a prevention's additional effect runs

- **Question**: One application of a prevention effect stops damage from two
  sources at once. Divine Deflection's "deals that much damage" names no source.
  Does it throw one lot or one per source?
- **Rules**: CR 615.5, 615.7, 615.13; CR of 2026-11-06. Rulings settle fixed
  additional effects: once for "if damage would be dealt" (Phantom Wurm,
  2022-12-08; Undergrowth Champion, 2015-08-25; Oathsworn Knight, 2019-10-04),
  once per source for "if a source would deal damage" (Nine Lives, 2020-06-23;
  Ironscale Hydra, 2020-01-24). None speaks to an effect scaled by the damage.
- **Decision**: Every additional effect follows those rulings: one run for the
  application, over all it covered, unless the text says "a source" (or "a
  creature", "a spell") would deal the damage or the effect names the source
  (Comeuppance's "that creature"), which run once per source with that source's
  share. A shield spanning a 2 and a 1 throws one 3, so an enrage target triggers
  once, and Channel Harm asks once. An effect naming the damaged recipient
  (Vigor's "that creature") runs once per recipient with its own share: the
  wording forces it.
- **Rejected**: One lot per source for every rider, the earlier reading (PR
  `#4738`): the Phantoms' ruling contradicts it, and keeping it for amounts alone
  gives one wording two counts, against CR 615.7's "the number of events or
  sources ... doesn't matter".
- **Site**: `Parun.Engine.Resolve.Effect.preventionRuns` and
  `Parun.Types.DamageR.eachSource`, proved by the scenarios
  "phantom-wurm-loses-one-counter-to-two-blockers" and
  "channel-harm-deals-one-lot-for-two-attackers".
- **Issue**: #2287, #14610.
