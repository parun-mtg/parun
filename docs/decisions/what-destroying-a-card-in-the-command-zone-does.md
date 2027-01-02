# What destroying a card in the command zone does

- **Question**: Clear, Fair Magic destroys a plane, a scheme, a vanguard or a
  conspiracy. Where does the card go?
- **Rules**: CR 408.1 says the command zone's objects can't be destroyed, and
  CR 701.8a defines destroying for a permanent alone; the card overrides both
  (CR 101.1). CR 311.2, 313.2, 314.2 and 315.3 each keep their card in the
  command zone when it would leave. CR of 2026-11-06. Naturalize 2's rulings of
  2024-11-08 remove a destroyed dungeon from the game.
- **Decision**: It is removed from the game, as a dungeon is. No permanent was
  destroyed and nothing was put into a graveyard, so nothing watching for
  either triggers; a plane leaving this way ends planeswalking abilities on the
  stack (CR 901.10a), and nobody planeswalks. A dungeon is not completed.
- **Rejected**:
  - Its owner's graveyard, which those rules let none of these cards be in.
  - Staying in the command zone, which would leave the card doing nothing to
    six of the things it names.
  - Completing the dungeon (CR 309.7): the ruling has its owner start again
    from the topmost room and says nothing of completing it.
- **Site**: `Parun.Engine.Resolve.Arms.Damage.destroyTracking`. Proved by the
  scenarios `naturalize-2-destroys-a-dungeon-which-is-not-completed`,
  `clear-fair-magic-destroys-a-vanguard-a-conspiracy-and-a-scheme` and
  `planechase/cr-901-10a-clear-fair-magic-destroying-the-plane-ends-the-planeswalking-ability`.
- **Issue**: #16908.
