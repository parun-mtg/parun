# How many times a prevention's additional effect runs

- **Question**: One application of a prevention effect stops damage from two
  sources at once. Divine Deflection's "deals that much damage" names no source.
  Does it throw one lot or one per source? Likewise a replacement's effects run
  instead of the damage, Lichenthrope's "put that many -1/-1 counters on it":
  observable beside Vizier of Remedies, which saves one counter per placement.
- **Rules**: CR 510.2, 615.5, 615.7, 615.13, 700.1; CR of 2026-11-06. Rulings settle fixed
  additional effects: once for "if damage would be dealt" (Phantom Wurm,
  2022-12-08; Undergrowth Champion, 2015-08-25; Oathsworn Knight, 2019-10-04),
  once per source for "if a source would deal damage" (Nine Lives, 2020-06-23;
  Ironscale Hydra, 2020-01-24). For a
  replacement, Force Bubble (2004-10-04) takes 6 damage at once as one 6. None
  speaks to a prevention's effect scaled by the damage.
- **Decision**: Every additional effect follows those rulings: one run for the
  application, over all it covered, unless the text says "a source" (or "a
  creature", "a spell") would deal the damage or the effect names the source
  (Comeuppance's "that creature"), which run once per source with that source's
  share. A shield spanning a 2 and a 1 throws one 3, so an enrage target triggers
  once, and Channel Harm asks once. An effect naming the damaged recipient
  (Vigor's "that creature") runs once per recipient with its own share: the
  wording forces it. A replacement's effects run on the same terms: once over
  the sum for "if damage would be dealt" (Lichenthrope, Dralnu, Lich Lord), per
  source for "if a source would deal damage" (Soul-Scar Mage), per recipient
  where they name it (Crumbling Sanctuary's "that player"). Nefarious Lich so
  exiles the whole sum or can't, and no order of its hits is asked for.
- **Rejected**: One lot per source for every rider, the earlier reading (PR
  `#4738`): the Phantoms' ruling contradicts it, and keeping it for amounts alone
  gives one wording two counts, against CR 615.7's "the number of events or
  sources ... doesn't matter". One run per hit for a replacement, on CR 614.6
  replacing each event separately, with Nefarious Lich's hits ordered by its
  controller (CR 101.4c), the earlier reading (#13055): CR 700.1 lets the text
  define the event, here everything dealt at once.
- **Site**: `Parun.Engine.Resolve.Effect.preventionRuns`,
  `Parun.Engine.Replacement.joinInsteads` and `Parun.Types.DamageR.eachSource`,
  proved by the scenarios "phantom-wurm-loses-one-counter-to-two-blockers",
  "channel-harm-deals-one-lot-for-two-attackers",
  "lichenthrope-beside-vizier-of-remedies-dies-to-two-blockers-in-one-placement-of-counters",
  "nefarious-lich-hit-by-two-at-once-can-t-exile-the-sum-and-exiles-none",
  "soul-scar-mage-puts-counters-on-once-for-each-of-two-simultaneous-dealers" and
  "crumbling-sanctuary-exiles-each-players-own-share-of-simultaneous-damage".
- **Issue**: #2287, #14610, #15225.
