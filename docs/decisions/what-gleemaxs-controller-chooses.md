# What Gleemax's controller chooses

- **Question**: Gleemax says "You choose all targets for all spells and
  abilities." Whose targets are legal, who says how many there are, and what of
  effects that change targets?
- **Rules**: CR 109.5, 115.7, 601.2c, 603.3d, 613.7, 702.11b, 707.10c; CR of
  2026-11-06. The card has no ruling.
- **Decision**: Its controller answers every question of targets: how many where
  the number varies, which ones, and the new ones where an effect changes or
  copies. What is legal is still judged for the spell's or ability's controller,
  who stays "you" (CR 109.5): that player's own hexproof creature may be named and
  an opponent's may not. Dividing damage, choosing modes and choosing whether to
  cast or copy stay where they were. Of two Gleemaxes the later timestamp
  applies, as for any two effects handing on one choice.
- **Rejected**: (a) Leaving the number to the controller, which would let "up to
  one target" be answered with none and nothing be chosen. (b) Judging legality
  for Gleemax's controller, which would make them the one who aims.
- **Site**: `Parun.Engine.PlayerEffect.targetDecider`, proved by the scenarios
  `gleemax-chooses-the-target-of-an-opponents-trigger`,
  `gleemax-chooses-how-many-targets-an-opponents-spell-has`,
  `gleemax-chooses-the-new-target-of-a-copied-spell` and
  `gleemax-chooses-the-new-target-of-a-deflected-spell`.
- **Issue**: #16679.
