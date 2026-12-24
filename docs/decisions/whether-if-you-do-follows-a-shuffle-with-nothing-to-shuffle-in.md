# Whether "if you do" follows a shuffle with nothing to shuffle in

- **Question**: Mirror-Mad Phantasm's "This creature's owner shuffles it into
  their library. If that player does, they reveal cards ..." resolves after the
  Phantasm has died. The library is shuffled all the same (CR 701.24c). Did
  that player do it?
- **Rules**: CR 118.3, 118.11, 118.12 with its Standstill example, 701.24c; the
  Phantasm's rulings of 2011-09-22 don't say (Scryfall, 2026-12-24); CR of
  2026-11-06.
- **Decision**: No. The instruction is a mandatory cost (CR 118.12), and
  shuffling in an object that is gone can't be started, as Standstill can't be
  sacrificed once exiled. One that was there but went elsewhere by a
  replacement was still paid (CR 118.11).
- **Rejected**: The bare shuffle as "does". CR 701.24c shuffles the library
  because the object could not be moved, not as the act the cost names, and the
  reveal would put the owner's library into their graveyard.
- **Site**: `Parun.Engine.Resolve.Common.carriedOut`. Proved by the scenarios
  `cr-118-12-mirror-mad-phantasm-killed-in-response-reveals-nothing` and
  `cr-118-11-mirror-mad-phantasm-kept-in-the-command-zone-still-reveals`.
- **Issue**: #15561.
