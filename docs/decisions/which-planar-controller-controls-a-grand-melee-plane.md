# Which planar controller controls a Grand Melee plane

- **Question**: In Grand Melee Planechase each player who starts with a turn
  marker is a planar controller (CR 901.14a), and CR 901.6 makes the planar
  controller "whoever the active player is". Once several planes are face up,
  who controls each, and who controls it once its marker has passed on?
- **Rules**: CR 807.4, 807.4c, 901.6, 901.14a, 901.14b; no ruling; CR of
  2026-11-06.
- **Decision**: The planar controller of the turn marker it was turned face up
  under: its holder, the active player of that marker's turn, or CR 901.6's
  heir while the marker waits at a departed holder's seat. A plane passes with
  its marker, so the player to the left controls it once the marker reaches
  them (CR 807.4c), even before their turn begins.
- **Rejected**: (a) The player who turned it up, for as long as they play: CR
  901.6 ends a planar controller's designation when a different player becomes
  the active player, which the marker's passing does. (b) The active player of
  whichever turn is being worked: it gives one player every plane at once,
  which CR 901.14a's several planar controllers exclude.
- **Site**: `Parun.Engine.Plane.planarControllerOf`, proved by
  `Parun.PlanechaseSpec`'s "CR 901.6 a Grand Melee plane is its own marker
  holder's" and "CR 901.11c a Grand Melee planeswalk walks away from every
  face-up plane".
- **Issue**: #9166.
