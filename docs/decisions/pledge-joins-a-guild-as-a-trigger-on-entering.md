# Pledge joins a guild as a trigger on entering

- **Question**: Guildmark and Guilded Lotus have "Pledge (Join a two-colored
  guild if you haven't already this game.)" and no rule defines the word. When
  does its controller join?
- **Rules**: CR 603.6a, 614.1c, 106.5 (CR of 2026-11-06); neither card has a
  ruling.
- **Decision**: As a triggered ability for the permanent entering, asked on its
  resolution whether the player has a guild already. Until then the guild's
  colors are undefined and the mana abilities add nothing; a pledge that is
  countered joins none.
- **Rejected**: A replacement, "as this enters, join": the reminder text says
  neither "as" nor "with", which is how CR 614.1c's effects read. An ability of
  the spell: an artifact put onto the battlefield would never pledge.
- **Site**: `data/cards/guildmark.json` and `data/cards/guilded-lotus.json`.
  Proved by the scenario
  `guilded-lotus-adds-no-mana-until-its-pledge-resolves-then-its-guild-s-colors-in-any-combination`.
- **Issue**: #16860.
