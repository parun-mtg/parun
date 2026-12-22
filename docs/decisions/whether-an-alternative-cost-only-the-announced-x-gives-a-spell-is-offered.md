# Whether an alternative cost only the announced X gives a spell is offered

- **Question**: Henzie "Toolbox" Torre gives each creature spell you cast with
  mana value 4 or greater blitz. Endless One ({X}) has mana value 4 only once
  X is announced as 4. May its caster announce the blitz cost?
- **Rules**: CR 202.3e, 601.2b, 601.2e, 601.3a, 601.3b, 702.152a; CR of
  2026-11-06. CR 601.2b lists the alternative cost before X, and CR 601.3a and
  601.3b let a player look ahead to X for a prohibition and for flash, naming no
  alternative cost. No ruling on Henzie covers {X}. Glarb, Calamity's Augur's
  ruling has the caster choose an X that makes the spell's mana value 4 or
  greater.
- **Decision**: Yes, where some payable X gives the spell the ability offering
  the cost. CR 601.2e judges the X announced: a blitz cast at X = 3 is taken
  back.
- **Rejected**: Reading CR 601.2b's sentences as an order in which each
  announcement must be legal when made, X then being 0: the spell cast at X = 4
  is one Henzie says has blitz, and its caster could not use it. CR 601.2b is one
  step, and CR 601.2e judges the proposal after all of it.
- **Site**: `Parun.Engine.Cost`'s `keywordXs` and `offeredAt`, proved by the
  scenarios
  `henzie-blitzes-endless-one-at-x-4-and-takes-the-blitz-back-at-x-3` and
  `henzie-does-not-offer-endless-one-a-blitz-three-mountains-cannot-bring-to-mana-value-4`.
- **Issue**: #14206.
