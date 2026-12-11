# When a departed Grand Melee player's turn would have begun

- **Question**: CR 800.4m ends a departed player's "until your next turn"
  effects when that turn would have begun. In Grand Melee, which turns are in
  progress depends on the markers (CR 807.4c, 807.4d), so when is that?
- **Rules**: CR 800.4k, 800.4m, 807.4c, 807.4d; CR of 2026-11-06.
- **Decision**: When the marker that passed their seat begins its next turn,
  for the next player to their left.
- **Rejected**: As the marker passes their seat, at the end of the turn on
  their right: the next holder may still wait (CR 807.4d), and no turn begins
  until one does. As they leave: CR 800.4m forbids it.
- **Site**: `Parun.Engine.Engine.beginMarked`'s `departedSeats`, read by
  `Parun.Engine.GrandMelee.departedRightOf`. `Parun.GrandMeleeSpec`'s
  "CR 702.26n a departed player's next turn would have begun as the marker's
  next turn begins" proves it.
- **Issue**: #3003.
