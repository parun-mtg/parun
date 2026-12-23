# Whether a perpetual effect follows a card home from a subgame

- **Question**: A main-game effect changed a card "perpetually" (Alchemy), and
  the card then went into a Shahrazad subgame. Does the change apply again once
  the card is back in the main game?
- **Rules**: CR 400.7, 730.1b, 730.2, 730.4a, 730.5; no rule names
  perpetually, and no ruling covers this; CR of 2026-11-06.
- **Decision**: Yes, for every card, drawn in the subgame or not, and for one a
  subgame's wish took out of the main game. The effect was made in the main
  game and is used there, so CR 730.1b does not stop it, and Wizards' Jumpstart:
  Historic Horizons article (2021-07-29) says perpetual modifications "persist
  beyond zone transfers". It does not apply inside the subgame.
- **Rejected**: Ending it, CR 400.7's default, which would override the
  perpetual reading at this one move and no other. Keeping it only on a card
  that never left its library in the subgame, which no rule distinguishes.
- **Site**: `Parun.Engine.Setup.followHome`, proved by the scenarios
  `data/scenarios/setup/mine-security-s-kavu-drawn-in-a-shahrazad-subgame-still-costs-0-in-the-main-game.json`
  and `data/scenarios/outside-the-game/pearl-collector-s-lifelink-follows-a-creature-a-subgame-s-living-wish-takes.json`.
- **Issue**: #14891.
