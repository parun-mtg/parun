# Which seats Grand Melee's three-seat window counts

- **Question**: CR 807.4d stops a player beginning their turn while a marker is
  in "the three seats to their left". Does a departed player's seat count as
  one of the three?
- **Rules**: CR 801.2c, 807.2a, 807.4d, 807.4h; CR of 2026-11-06.
- **Decision**: No. The window is the three nearest players still in the game.
- **Rejected**: Counting departed seats, which lets markers bunch up as the
  table empties. CR 807.4d's purpose is to keep each holder's range of
  influence (CR 807.2a) clear of the others, and range closes up over a departed
  seat (CR 801.2c, 807.4h).
- **Site**: `Parun.Engine.GrandMelee.crowded`. `Parun.GrandMeleeSpec`'s "CR
  807.4d a marker waits while another is within three seats on its left".
- **Issue**: #3003.
