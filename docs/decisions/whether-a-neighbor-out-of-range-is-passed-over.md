# Whether a neighbor out of range is passed over

- **Question**: Under a limited range of influence, "the player to your right"
  (Hithlain Rope), "the opponent to your left" (Barroom Brawl) or "the nearest
  opponent" in a direction (Teyo, Geometric Tactician) can sit out of the
  controller's range. Is it the next such player in range, or nobody?
- **Rules**: CR 801.2, 801.2c, 801.2d, 801.4, 801.5c, 801.10, 801.11; CR of
  2026-11-06. Mystic Barrier's ruling of 2013-10-17, on Teyo's clause: "In formats
  like Emperor, other rules may prohibit you from attacking that player."
- **Decision**: Nobody. The seat is found over the whole table, and the part of
  the effect naming a player out of range does nothing (CR 801.10): the Rope
  stays, the Brawl offers no copy, and a player whose nearest opponent Teyo's
  controller can't reach attacks nobody. The cut on an object is the object's own:
  what that player controls is out of range and no target for the Brawl, but for a
  battle a player in range protects (CR 801.2d), which it may target.
- **Rejected**: The next one in range, from CR 801.11's "doesn't see". That rule
  hides objects and events, and a seat is neither: CR 801.2 measures range in
  seats, and CR 801.5c finds the closest player to the left beyond it. Passing
  over also goes round the table, so the player to your right could be the one on
  your left, and the ruling's "that player" would be another, attackable one.
- **Site**: `Parun.Engine.Players.namedUncut`,
  `Parun.Engine.PlayerEffect.soleAttackable`, and, for a filter, the range cut on
  the object it matches. The scenarios
  `hithlain-rope-stays-when-the-player-to-your-right-is-out-of-range`,
  `barroom-brawl-is-offered-to-nobody-once-the-opponent-to-your-left-is-out-of-range`,
  `barroom-brawl-has-no-target-while-the-opponent-to-your-left-is-out-of-range`,
  `barroom-brawl-may-fight-a-battle-in-range-of-an-opponent-out-of-range` and
  `teyo-does-not-see-an-opponent-out-of-its-controllers-range`.
- **Issue**: none.
