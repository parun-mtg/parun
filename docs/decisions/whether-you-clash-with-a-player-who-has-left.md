# Whether you clash with a player who has left

- **Question**: Marvo, Deep Operative's "clash with defending player" resolves
  after that player left the game. Does Marvo's controller clash alone, and so
  win?
- **Rules**: CR 508.5, 609.3, 701.30a-d, 701.14b; CR of 2026-11-06. Marvo has
  no rulings.
- **Decision**: Yes. The instruction has both players clash (CR 701.30b), and
  CR 609.3 does as much of it as possible: the controller reveals, decides and
  has clashed. With no other card revealed theirs has the highest mana value
  (CR 701.30d), as against an opponent with an empty library
  (`whether-a-player-with-an-empty-library-clashes.md`).
- **Rejected**: Nothing happens, as in a fight missing one creature: CR 701.14b
  says that of a fight, and CR 701.30 says nothing like it of a clash.
- **Site**: `Parun.Engine.Resolve.Common.clash`'s `named`. Proved by the
  scenario `marvo-clashes-alone-once-the-defending-player-has-left`.
- **Issue**: #15860.
