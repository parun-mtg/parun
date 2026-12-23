# Who decides when two players control each other

- **Question**: Alice controls Bob with Mindslaver, and on his turn searches
  her library with Evolving Wilds while Bob controls Opposition Agent. Each
  player controls the other. Who chooses what Alice finds?
- **Rules**: CR 724.1a, 724.4, 724.5, 724.9; CR of 2026-11-06. CR 724.1a orders
  effects on one player, not on two, and no ruling covers this.
- **Decision**: Bob. Control is followed from the player choosing to their
  controller, to that player's controller, and so on, stopping before a player
  already passed. So each of the two decides for the other, as each effect says
  of the player it names, and both see what either sees.
- **Rejected**: Alice, the chain coming back to her. Bob would decide for
  himself by the same walk, so each effect would do nothing. The newer effect
  alone working: CR 724.1a says that only of effects on the same player.
- **Site**: `Parun.Engine.Decide.controlChain`;
  `player-effect/cr-724-5-two-players-controlling-each-other-each-decide-for-the-other`
  proves it.
- **Issue**: #14884.
