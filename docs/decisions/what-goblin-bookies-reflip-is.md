# What Goblin Bookie's reflip is

- **Question**: No rule defines a reflip. Is Goblin Bookie's "reflip any coin"
  the same coin flipped again, or a new CR 705.1 flip by the player who
  activated it? The answer decides whether the flipper calls again, whether
  "whenever you flip a coin" sees one flip or two, whether Krark's Thumb
  doubles the reflip, and whose flip a reflip of another player's coin is.
- **Rules**: CR 705.1, 705.2, 705.3, 614.1a (CR of 2026-11-06); the card has
  no rulings. Pippa, Duchess of Dice's ruling makes a reroll a new roll by the
  rerolling player and says nothing about coins.
- **Decision**: The same coin, flipped again by its flipper under the same call.
  The first face is discarded and records nothing, so the coin is one CR 705.1
  event. No replacement applies to the reflip, and Krark's Thumb's ignore is
  chosen once the coins it flipped are done being reflipped.
- **Rejected**: A new flip by the reflipping player, on the analogy of Pippa's
  reroll: "reflip" names a coin already flipped, not an instruction to flip one,
  and CR 705.2 lets only the flipper win or lose, which a flip by another player
  could not satisfy for the original instruction.
- **Site**: `Parun.Engine.Event.Flip.settleCoins`, through
  `Parun.Engine.Resolve.Effect.reflipWindow`. Proved by the scenarios
  `coin/cr-705-1-goblin-bookie-reflips-another-player-s-won-flip` and
  `coin/cr-705-1-goblin-bookie-reflips-one-of-krark-s-thumb-s-coins-before-the-flipper-keeps-one`.
- **Issue**: #4017.
