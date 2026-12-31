# When an outer throw is thrown again

- **Question**: A die is rolled or a coin flipped; inside that throw's window an
  ability rerolls a Die creature, and inside the reroll's window another ability
  chooses the first throw, the reroll of another Die creature or not (Pippa,
  Duchess of Dice; Goblin Bookie). Is the first thrown again at once, or once
  the reroll is done? And how often, where two abilities choose it? And where
  the ability is activated inside the payment for a modifier rerolling that
  first throw (Monitor Monitor's {1}, paid with Vexing Puzzlebox)?
- **Rules**: CR 608.2c, 608.2d, 705.1, 706.2, 706.2b; Pippa's rulings of
  2020-02-29, which let an ability reroll a Die creature at any time and make a
  reroll the roll of the player who makes it. No rule describes a roll inside a
  roll. CR of 2026-11-06.
- **Decision**: Once the inner reroll is done, a die once for each ability that
  chose it, in the order they did, each as that ability's controller's roll; a
  coin once, however many did, since a reflip records nothing. Inside a payment,
  once the payment is over: the rerolls it asked for first, then the modifier's
  own, of the die in the place it was taken over, whoever threw it since. A
  payment that fails (CR 734.1) leaves the rerolls whose mana ability stands,
  and the modifier is offered again over what they show.
- **Rejected**: At once: CR 706.2b has a reroll modify the roll it reaches, and
  that roll waits on the abilities inside its window, as it does for a reroll
  asked for there directly. One throw of a die for them all: it drops an ability
  paid for. The modifier's own reroll first: it is paid for only after them.
  Dropping a picked die another player has since rerolled as no longer one "you
  rolled": the die was picked as the offer was taken.
- **Site**: `Parun.Engine.Resolve.Arms.Damage.rethrow`,
  `Parun.Engine.Resolve.Effect.throwSettled`'s `rethrownEach`, `askPaying` and
  `rerollingDice` and
  `Parun.Engine.Event.Flip.landedCoins`, proved by the scenarios
  `cr-706-2b-a-die-creature-s-outer-reroll-is-thrown-again-once-the-inner-one-is-done`,
  `cr-706-2b-a-die-creature-s-outer-reroll-is-thrown-again-for-each-reroller`,
  `cr-608-2d-goblin-bookie-inside-a-die-creature-s-reroll-rerolls-the-roll-further-out`,
  `cr-706-2b-a-roll-s-other-die-is-rerolled-from-inside-a-nested-reroll`,
  `cr-705-1-goblin-bookie-inside-a-die-creature-s-reroll-reflips-the-flip-s-other-coin`,
  `cr-706-2b-goblin-bookie-inside-monitor-monitor-s-payment-rerolls-the-die-creature`,
  `cr-706-2b-monitor-monitor-rerolls-the-die-picked-once-its-payment-s-rerolls-are-made`,
  `cr-706-2b-goblin-bookie-inside-a-single-die-modifier-s-payment-rerolls-the-die-first` and
  `cr-734-1-a-reroll-asked-for-inside-a-payment-that-fails-is-still-made`.
- **Issue**: #8628, #16595, #16596.
