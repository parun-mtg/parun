# What Call to Arms counts once its chosen player leaves

- **Question**: Call to Arms reads "nontoken permanents the chosen player
  controls". When that player leaves the game, does CR 800.4i's "information
  about a specific player" keep their last-known permanents counting, or does
  the count read the battlefield now, where CR 800.4a has removed them?
- **Rules**: CR 800.4a, 800.4i, 611.3a, 603.8; Call to Arms's rulings of
  2009-10-01; CR of 2026-11-06.
- **Decision**: The battlefield now. Which permanents a player controls is
  information about those objects, not about the player, and the rulings have
  the game "continually count" them. A departed player controls none, so no
  colour is most common: the pump stops and the state trigger sacrifices it.
- **Rejected**: The departed player's last-known permanents. Read as covering
  what a player controlled, CR 800.4i would freeze the count for the rest of
  the game, a pump no permanent on the battlefield supports, beside CR 800.4a
  removing exactly those permanents.
- **Site**: `Parun.Engine.Filter.sharesAnchored`'s `Anchor.AnyObject` arm and
  `Parun.Engine.Filter`'s `HeldBy` `NamedBySource` arm. Proved by the scenario
  call-to-arms-stops-pumping-and-is-sacrificed-once-its-chosen-player-leaves.
- **Issue**: #13669.
