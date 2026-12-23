# Whether players leaving together exile what they control as one event

- **Question**: Two players lose at once, each controlling a permanent another
  player owns. Are both permanents exiled in one event, or one player's after
  the other's? Observable beside Ketramose, the New Dawn, which draws one card
  or two.
- **Rules**: CR 704.3, 800.4a, 800.4c, 603.2c; CR of 2026-11-06. No ruling.
- **Decision**: One event. Each player's exile happens "as soon as the player
  leaves the game" (CR 800.4a), and players who lose in one state-based action
  check leave at the same moment (CR 704.3). It stays an event of its own,
  after the leaving: CR 800.4a's "Then", and it is not a state-based action.
- **Rejected**: One event for each player. CR 800.4a speaks of one player at a
  time, but no rule puts one player's exile before another's, so the order
  would be the engine's own.
- **Site**: `Parun.Engine.Departure.remainingControlledExiled`, proved by the
  scenario
  `data/scenarios/simultaneous-moves/two-players-losing-together-exile-one-event-for-ketramose.json`.
- **Issue**: #14857.
