# What a count reads of a player who has left the game

- **Question**: Hoard Hauler's hit kills the player whose artifacts its trigger
  counts. Does the count read the battlefield, where CR 800.4a has removed
  them, or what that player controlled just before leaving?
- **Rules**: CR 800.4i, 800.4a, 603.4, 608.2h, 704.3; CR of 2026-11-06.
- **Decision**: What they had just before leaving. A one-shot effect, or an
  intervening "if", that asks what one specific player controls or holds
  requires "information about a specific player" (CR 800.4i). A player losing in
  a state-based action check had what that same check destroyed. A count over a
  group ("an opponent", "each other player") leaves a departed player out, and a
  comparison sets their last known count against the players still in the game.
  A copy effect naming "each artifact and creature they controlled" (Miss
  Highwater) copies the same permanents, since it too only reads them.
  Continuous effects and state triggers read the board as it is:
  [What Call to Arms counts once its chosen player leaves](what-call-to-arms-counts-once-its-chosen-player-leaves.md).
- **Rejected**: Nothing. CR 608.2h's example of information from the game is a
  number of creatures on the battlefield, and Cavern-Hoard Dragon's ruling
  (2023-06-16) counts "as the ability resolves"; neither speaks of a player who
  left, which is what CR 800.4i is for.
- **Site**: `Parun.Engine.Count.departedHoldings`, over what
  `Parun.Engine.Departure.fileHoldings` files; `Filter.recallsDeparted` marks the
  contexts that ask. Proved by the `data/scenarios/departure/cr-800-4i-*`
  scenarios for Hoard Hauler, Asylum Visitor, Cavern-Hoard Dragon, Battle Angels of
  Tyr, Killmonger
  and Anticognition. The copies are `Parun.Engine.Resolve.Slots.departedMatching`,
  proved by the `miss-highwater-*` scenarios.
- **Issue**: #15255, #15938.
