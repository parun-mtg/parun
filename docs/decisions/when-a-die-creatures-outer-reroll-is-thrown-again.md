# When a Die creature's outer reroll is thrown again

- **Question**: A Die creature is being rerolled; inside that throw's window an
  ability rerolls a second one, and inside the second's window another ability
  rerolls the first (Pippa, Duchess of Dice; Goblin Bookie). Is the first
  thrown again at once, or once the second's reroll is done? And how often,
  where two abilities choose it?
- **Rules**: CR 608.2c, 608.2d, 706.2, 706.2b; Pippa's rulings of 2020-02-29,
  which let an ability reroll a Die creature at any time and make a reroll the
  roll of the player who makes it. No rule describes a roll inside a roll. CR
  of 2026-11-06.
- **Decision**: Once the second's reroll is done, once for each ability that
  chose it, in the order they did, each as that ability's controller's roll.
- **Rejected**: At once: CR 706.2b has a reroll modify the roll it reaches, and
  that roll waits on the abilities inside its window, as it does for a reroll
  asked for there directly. One throw for them all: it drops an ability paid
  for.
- **Site**: `Parun.Engine.Resolve.Arms.Damage.rethrow` and
  `Parun.Engine.Resolve.Effect.throwSettled`'s `rethrownAt`, proved by the
  scenarios
  `cr-706-2b-a-die-creature-s-outer-reroll-is-thrown-again-once-the-inner-one-is-done`
  and
  `cr-706-2b-a-die-creature-s-outer-reroll-is-thrown-again-for-each-reroller`.
- **Issue**: #8628.
