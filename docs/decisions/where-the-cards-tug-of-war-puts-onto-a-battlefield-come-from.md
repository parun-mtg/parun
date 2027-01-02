# Where the cards Tug of War puts onto a battlefield come from

- **Question**: Each player sets aside cards from their main-game library, which
  enter the subgame's battlefield after the mulligans, and the winner puts one
  of them onto the main battlefield "rather than shuffling it into their
  library". Does each enter from a library, where Grafdigger's Cage stops a
  creature card, or from no zone?
- **Rules**: CR 303.4g, 400.4a, 730.2, 730.5; Tug of War's rulings of
  2022-10-07; CR of 2026-11-06.
- **Decision**: From its owner's library both times. CR 730.2 makes the
  main-game library's cards the subgame library's, and CR 730.5 puts them back
  into the main-game library, then shuffles: the card replaces the shuffling. A
  card that can't enter stays in the library and is shuffled there.
- **Rejected**: From outside the game. A card set aside that then couldn't
  enter, an Aura with nothing to enchant say, would be in no zone for the whole
  subgame.
- **Site**: `Parun.Engine.Setup.putOutAside` and `putOneOut`, proved by
  `data/scenarios/grafdiggers-cage-keeps-a-creature-card-tug-of-war-set-aside-in-its-library.json`.
- **Issue**: #16919.
