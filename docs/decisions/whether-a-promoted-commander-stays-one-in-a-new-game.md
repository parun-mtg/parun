# Whether a promoted commander stays one in a new game

- **Question**: Year-End Review promotes a creature card to commander, then
  the game restarts, or the card was promoted inside a subgame that ends. Is
  the card still a commander?
- **Rules**: CR 728.1, 728.5a, 730.1b, 730.5c, 903.3; CR of 2026-11-06.
- **Decision**: Yes, everywhere. CR 903.3 makes the designation an attribute of
  the card itself, not an effect of one game, so it begins a restarted game or
  a subgame in the command zone and is a commander when a subgame ends.
- **Rejected**: Reading the promotion as a definition of the game it happened
  in (CR 730.1b). CR 730.5c would then put the card into the main-game command
  zone, where its owner could not cast it.
- **Site**: `Parun.Engine.Commander.promote` and `Parun.Engine.Setup.funnelBack`,
  proved by `Parun.CommanderSpec`'s "a card promoted to commander in a subgame
  is still one in the main game" and "a promoted commander begins the restarted
  game in the command zone".
- **Issue**: #16505.
