# Whether "players being attacked" are only the attacking player's

- **Question**: Norn's Decree's "Whenever a player attacks, if one or more
  players being attacked are poisoned". Under the shared team turns option carol
  attacks poisoned bob and her teammate dave attacks alice. Is bob one of the
  "players being attacked" for dave's trigger?
- **Rules**: CR 508.6, 805.10a, 805.10c; CR of 2026-11-06.
- **Decision**: Yes, so dave draws too. The phrase names no attacker, and CR
  508.6 makes bob attacked by whoever controls a creature attacking him. A card
  that means one player's attacks says so (Undercellar Sweep's "a player you're
  attacking").
- **Rejected**: Only the players the triggering player is attacking, off CR
  805.10c's "one specific attacking player". That rule reads "attacking player",
  which this clause does not say.
- **Site**: `Parun.Types.Filter.IsAttackedBy`, whose nest narrows the attackers
  where a card does. The scenario
  cr-508-6-norn-s-decree-reads-every-player-being-attacked proves it.
- **Issue**: #14426.
