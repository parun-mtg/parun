# When a space sculptor's controller makes its other state-based choices

- **Question**: CR 101.4 has the active player make every choice required
  before the next player makes any; CR 702.158c has every player without a
  space sculptor choose sectors before any player with one does. In one check
  the active player controls the sculptor and owes a legend choice too. Does
  that choice keep its place in turn order, or wait with the sectors?
- **Rules**: CR 101.4, 101.4b, 101.4c, 702.158c, 704.3, 704.5j, 704.5u; CR of
  2026-11-06. Space Beleren's rulings order the sector choices alone.
- **Decision**: Only the sectors wait. The check's questions are put in turn
  order, each player answering all of theirs, except that a sculptor's
  controller leaves its sectors to a second round, in turn order again.
- **Rejected**: Everything a sculptor's controller owes waiting with its
  sectors: CR 702.158c orders sector choices alone, so CR 101.4 still orders
  the rest. Every sector asked after every other choice: a player without a
  sculptor would then answer theirs after a later player's legend choice, which
  no rule asks for.
- **Site**: `Parun.Engine.Sba.checkOnce`, through `askInTurn` and
  `Parun.Engine.SpaceSculptor.owed`. The scenario
  `cr-702-158c-a-space-sculptor-s-controller-holds-back-only-its-sectors`
  proves it.
- **Issue**: #14797.
