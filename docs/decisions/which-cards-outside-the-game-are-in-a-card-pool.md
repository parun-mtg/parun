# Which cards outside the game are in a card pool

- **Question**: Worldknit asks whether "every card in your card pool started
  the game in your library or in the command zone". The game sees a player's
  sideboard, not their picks. Does a basic land in it make the answer no?
- **Rules**: CR 100.2b, 100.4b, 905.1d (CR of 2026-11-06); Worldknit's rulings
  of 2014-05-29 say what a card pool holds, and Sovereign's Realm's of
  2016-08-23 that a limited sideboard "is considered to have as many cards
  named Plains, Island, Swamp, Mountain, and Forest as needed".
- **Decision**: Cards of those five names outside the game count for nothing.
  Every other card there, and every card exiled before the game (CR 607.2n), is
  a pool card that did not start in the library or the command zone.
- **Rejected**: Counting every sideboard card, which would switch Worldknit off
  for the undrafted basic lands a limited player always has. Counting no basic
  land card, which would pass over a drafted snow-covered land or Wastes: the
  same ruling treats those as drafted cards. A drafted Plains left out of the
  deck goes unseen, since no deck list says which were drafted.
- **Site**: `Parun.Engine.Setup.notePools`, proved by `Parun.SetupSpec`'s "CR
  905.1d" case.
- **Issue**: #16380.
