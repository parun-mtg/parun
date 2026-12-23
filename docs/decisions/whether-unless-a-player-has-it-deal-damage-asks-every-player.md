# Whether "unless a player has it deal damage" asks every player

- **Question**: Barbarian Bully gets +2/+2 "unless a player has this creature
  deal 4 damage to them". Is every player offered the damage, so that two may
  each take 4, or does the first player to accept end the asking?
- **Rules**: CR 118.12a, 608.2e, 101.4, 101.4b; CR of 2026-11-06. CR 118.12a
  rewrites the sentence as "a player may", naming no player. The card has no
  ruling; Wild Might's and Nakaya Shade's of 2004-10-04, on "unless any player
  pays", say each player gets the option.
- **Decision**: Every player is asked, in APNAP order and before any damage is
  dealt, told the earlier answers; each who accepts is dealt 4, and the pump
  applies only if nobody accepted. Browbeat's "any player may" shape.
- **Rejected**: Stopping at the first acceptance. Nothing in CR 118.12a cuts
  the offer short, and the sibling rulings give the option to each player. Sin
  Prodder alone stops there, by its own ruling of 2016-04-08
  (`MayPass.UntilAccepted`).
- **Site**: `Parun.Engine.Resolve.exercises`, over
  `data/cards/barbarian-bully.json`'s `Optional` asked of `Relative AnyPlayer`;
  proved by the scenario
  `cr-118-12a-barbarian-bully-deals-4-to-each-player-who-takes-it-and-stays-2-2`.
- **Issue**: #12913.
