# Which creatures are "those creatures" after a forced attack on a class

- **Question**: Maddening Imp makes "non-Wall creatures the active player
  controls" attack, a rules change that CR 611.2c keeps live over the turn,
  then destroys "each of those creatures that didn't attack this turn". Is
  that the set as the ability resolved, or the class as the end step reads it?
- **Rules**: CR 611.2c, 508.1d, 603.7c, 805.9; CR of 2026-11-06.
- **Decision**: Both: every creature that was in the class as the ability
  resolved, together with every creature in it at the end step, that did not
  attack. A creature the requirement reached at either moment is one of
  "those creatures". "The active player" is the one named as the ability
  resolved (CR 805.9), so the end-step class reads that player, not whoever is
  active then.
- **Rejected**: The set alone spares a creature that came under the active
  player's control later, though the requirement reached it. The class alone
  spares a creature the Imp's controller took after it failed to attack.
- **Site**: `data/cards/maddening-imp.json`'s delayed ability, proved by the
  scenario
  `combat/cr-611-2c-maddening-imp-destroys-each-of-those-creatures-even-one-taken-away`:
  bob's stolen Grizzly Bears defeat the class alone, and a Savannah Lions alice
  casts afterwards defeats the set alone.
- **Issue**: #5445.
