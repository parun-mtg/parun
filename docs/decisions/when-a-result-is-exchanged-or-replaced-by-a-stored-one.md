# When a result is exchanged, or replaced by a stored one

- **Question**: A d6 shows 3. Vedalken Squirrel-Whacker may exchange it with
  base toughness 5, and Night Shift of the Living Dead may increase it by 1.
  CR 706.2b orders rerolls and then increases and decreases; where does a
  modifier that is neither go? Socketed Sprocketer's stored result asks the
  same.
- **Rules**: CR 706.2, 706.2b, 706.7, 701.12g, 608.2c; the Whacker's and the
  Sprocketer's rulings have the choice made once the results are seen, and
  say nothing of other modifiers; CR of 2026-11-06.
- **Decision**: Among the increases and decreases, after every reroll, in the
  order the player who rolled picks. So the 3 can become a 5 and then a 6, or a
  4 and then a 5 with base toughness 4.
- **Rejected**: Before the increases, or after them: CR 706.2b states two steps
  and no third. Before the rerolls: a reroll replaces the natural result, and
  would undo what the exchange did to the die while the creature kept its half.
- **Site**: `Parun.Engine.Resolve.Effect.throwSettled`'s `adjustingThrough`,
  proved by the scenarios
  `vedalken-squirrel-whacker-s-exchange-may-come-before-an-increase` and
  `vedalken-squirrel-whacker-exchanges-a-result-no-die-shows`.
- **Issue**: #16858.
