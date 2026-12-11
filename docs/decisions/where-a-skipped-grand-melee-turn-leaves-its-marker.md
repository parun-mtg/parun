# Where a skipped Grand Melee turn leaves its marker

- **Question**: In Grand Melee a player's turn comes when a turn marker
  reaches them (CR 807.4c). If an effect makes them skip that turn, what does
  the marker do?
- **Rules**: CR 500.11, 614.10, 807.4c, 807.4d, 807.4i (CR of 2026-11-06).
- **Decision**: As at the end of a turn they took: CR 807.4c's handoff runs,
  so the marker passes left (or stays, for a pending extra turn), and its new
  holder begins when CR 807.4d lets them.
- **Rejected**: The marker staying with the skipping player, who then has no
  turn under it and stalls it.
- **Site**: `Parun.Engine.Engine.beginMarked`. `Parun.GrandMeleeSpec`'s
  "CR 500.11 a skipped turn passes its marker on".
- **Issue**: #5746.
