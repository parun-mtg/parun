# Which range bounds a damage redirection's destination

- **Question**: Under limited range of influence, a redirection's live
  destination can lie outside the redirecting effect's controller's range, or
  outside the damage source's controller's range. What happens in each case?
- **Rules**: CR 801.10, 801.13a, 614.9; CR of 2026-11-06. 801.13a's Captain's
  Maneuver / Lava Axe example forces the second case: the destination outside
  the damage spell's controller's range is dealt nothing, and the remainder
  stays on the original recipient. Nothing addresses the first.
- **Decision**: Outside the redirecting effect's controller's range, the
  effect does nothing (CR 801.10, its part affecting an out-of-range player or
  object) and the damage stays on its original recipient, as CR 614.9's guard
  leaves it. Outside the damage source's controller's range, the redirected
  portion is dealt to no one (CR 801.13a). Both failing, the first wins: an
  effect that does nothing redirects nothing.
- **Rejected**: Only the source's range counts, so a redirection reaches a
  destination its controller cannot affect; and the redirector's range drops
  the damage as the source's does, which treats a 801.10 effect-does-nothing
  as a 801.13a portion-does-nothing.
- **Site**: `Parun.Engine.Replacement`'s `redirectDestination` and
  `sourceReaches`, proved by the scenarios
  `cr-801-13a-a-redirection-to-a-destination-outside-its`,
  `cr-801-13a-a-redirection-outside-the-damage-source-s-range-deals-nothing`,
  `cr-801-13a-captain-s-maneuver-outside-the-damage-source-s-range-deals-nothing`
  and `cr-801-13a-pariah-outside-the-damage-source-s-range-deals-nothing`.
- **Issue**: #13746.
