# Whether Spice Rack stops a second commander returning to the command zone

- **Question**: Spice Rack lets its chosen player "only have one commander in
  their command zone", and has them put "any excess commanders into their
  graveyard". Who picks the excess, when, and may a commander put there go back?
- **Rules**: CR 704.3, 903.9a; CR of 2026-11-06.
- **Decision**: The player picks the one to keep, as a state-based action. The
  others arrive in the graveyard, so CR 903.9a offers each the command zone as
  ever, and the limit is checked again. A player wanting both there is asked
  until they stop (CR 733.1b).
- **Rejected**: Refusing the return. The reminder text says what happens "if
  they ever have more than one", so a second can arrive.
- **Site**: `Parun.Engine.Sba.checkOnce` and
  `Parun.Engine.PlayerEffect.commanderLimit`, proved by the scenario
  `commander/cr-408-1-spice-rack-leaves-the-chosen-player-one-commander-in-the-command-zone`.
- **Issue**: #16809.
