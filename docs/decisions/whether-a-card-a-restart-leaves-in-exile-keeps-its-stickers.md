# Whether a card a restart leaves in exile keeps its stickers

- **Question**: CR 728.5 exempts a card from the restart, so it never moves and
  CR 123.5 has nothing to say. Karn Liberated's ruling has it that no action
  taken in the restarted game applies to the new one, and putting on a sticker
  was one.
- **Rules**: CR 123.5, 728.1, 728.5; Karn Liberated's ruling of 2020-08-07,
  "No actions taken in the game that was restarted apply to the new game";
  adjacent, Tug of War's ruling of 2022-10-07, "removes all stickers from it",
  on a commander going into a subgame; CR of 2026-11-06.
- **Decision**: It keeps them. It stays the same object, as its CR 728.4 "those
  cards" read needs. Every other card's stickers come off.
- **Rejected**: it loses them under the ruling, whose example is an effect
  carrying over rather than a change to a card that stays where it was.
- **Site**: `Parun.Engine.Setup.restartGame`, proved by `Parun.StickerSpec`'s
  "CR 728.5/123.2c a card left in exile keeps its stickers, one off an undrawn
  sheet still applying and one off a drawn sheet still used".
- **Issue**: #4887.
