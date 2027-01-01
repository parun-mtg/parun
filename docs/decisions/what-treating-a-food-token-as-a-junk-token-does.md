# What treating a Food token as a Junk token does

- **Question**: Bin Chicken says "You may treat Food tokens as though they were
  Junk tokens and vice versa." Which tokens does that reach, what do they
  become, and is the "may" ever asked?
- **Rules**: CR 111.10, 205.1b, 609.4, 611.3a, 613.1d, 613.1f, 613.8; no
  rulings (searched 2027-01-01); CR of 2026-11-06.
- **Decision**: Each Food token its controller controls is also a Junk with
  Junk's ability, and the reverse, as a static ability, for every player's
  effects and not its controller's alone. A nontoken Food is not reached. A
  token that is already both gains nothing, so no token has either ability
  twice. Nobody is asked: having the other type and ability takes nothing
  away.
- **Rejected**: A permission only Bin Chicken's controller sees (CR 609.4),
  invisible to an opponent's effect that counts or destroys Foods: a type seen
  by one player has no counterpart in the rules. Reaching opponents' tokens:
  their controllers alone could use them, and the "you" treating them is not
  them. Replacing the type: "as though" takes nothing from the token.
- **Site**: `data/cards/bin-chicken.json`. Proved by `data/scenarios`'
  `bin-chicken-returns-and-its-food-token-is-junk-too` and
  `bin-chicken-amasses-birds-for-each-junk-token-its-controller-has`.
- **Issue**: #16811.
