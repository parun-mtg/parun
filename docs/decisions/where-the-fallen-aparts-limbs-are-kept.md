# Where The Fallen Apart's limbs are kept

- **Question**: The Fallen Apart "enters with two arms and two legs" and loses
  them one by one; Togglodyte "enters turned on" and is toggled. Are these
  counters? What of a permanent that becomes a copy of one without entering?
- **Rules**: CR 122.1, 607.2e, 607.5a, 707.2; CR of 2026-11-06. Neither card has a
  ruling. B-I-N-G-O's and Water Gun Balloon Game's say that what is marked on a
  card's own printed track is no counter on the permanent.
- **Decision**: No counters: neither card says the word, so nothing proliferates,
  moves or removes a limb. Each is a number noted for the permanent as it
  enters. A permanent that became a copy without entering has noted nothing, and
  that reads as none: it has no arms or legs, or is turned off, and the next
  spell turns it on. Where only one kind of limb is left, that kind is removed.
- **Rejected**: (a) Named counters, which would let an opponent proliferate the
  legs back. (b) A copy that didn't enter being whole or turned on, which it never
  was.
- **Site**: `data/cards/the-fallen-apart.json`, whose note is ten for each arm and
  one for each leg, and `data/cards/togglodyte.json`; proved by the scenarios
  `the-fallen-apart-without-arms-can-attack-but-not-block` and
  `togglodyte-copied-without-entering-is-turned-off-until-a-spell-is-cast`.
- **Issue**: #16679.
