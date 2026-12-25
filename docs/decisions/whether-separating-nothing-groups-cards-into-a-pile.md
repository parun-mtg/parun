# Whether separating nothing groups cards into a pile

- **Question**: The Celestial Toymaker counts each spell or ability that caused
  a player "to group cards or permanents into a pile this turn". Does a spell
  told to separate cards or permanents count where there are none, such as Do
  or Die against a player with no creatures?
- **Rules**: CR 700.3, 700.3a, 700.3d, 609.3; CR of 2026-11-06. The Celestial
  Toymaker has no rulings.
- **Decision**: No. A pile may be empty (CR 700.3d), but CR 700.3 groups
  objects, and with none there was no card or permanent to group. One object is
  enough, though only one way to separate it is offered.
- **Rejected**: Yes, two empty piles having been made: it counts the piles,
  where the card counts the grouping of cards or permanents into them.
- **Site**: `Parun.Engine.Resolve.Common.recordPiles`. Proved by the scenario
  `cr-700-3-the-celestial-toymaker-does-not-count-a-separation-of-no-permanents`.
- **Issue**: #15970.
