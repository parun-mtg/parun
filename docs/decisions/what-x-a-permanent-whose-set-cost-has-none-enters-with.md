# What X a permanent whose set cost has none enters with

- **Question**: Thought Partition makes Walking Ballista's mana cost {5}. "This
  creature enters with X +1/+1 counters on it" still says X. Who sets it, and
  when?
- **Rules**: CR 107.3f, 107.3i, 107.3m; CR of 2026-11-06. CR 107.3m hands the
  permanent's abilities only an X chosen for one of the spell's costs, and this
  X is chosen for none. CR 107.3f leaves the time open: as it's put on the stack
  or as it resolves.
- **Decision**: Its caster names X as the spell is cast, and the permanent's
  enters abilities and a printed loyalty of X use that number. The X is in the
  spell's text, and every X on an object has one value.
- **Rejected**: Asking as the permanent enters, or as its enters trigger is put
  on the stack, which hides the number from players who could respond to the
  spell. Reading CR 107.3m as making it 0: that rule defines no value here, so
  CR 107.3f applies.
- **Site**: `Parun.Engine.Cast.freeX` and `Parun.Engine.AnnouncedX.readBy`,
  proved by
  `thought-partition-lets-walking-ballista-enter-with-the-x-its-caster-names`.
- **Issue**: #17016.
