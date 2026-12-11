# Where a removed turn marker's planes go

- **Question**: CR 807.4g removes a turn marker designated for removal as its
  holder's turn ends. Its holder is still playing, so CR 901.14b, about a
  departing holder, does not apply. Who controls the planes face up under the
  removed marker?
- **Rules**: CR 807.4e, 807.4g, 901.6, 901.14a, 901.14b; no ruling; CR of
  2026-11-06.
- **Decision**: Nobody: they go to the bottom of their owners' planar decks
  and nobody planeswalks, as CR 901.14b does for a planar controller whom
  nobody replaces.
- **Rejected**: (a) Their old holder keeps them: CR 901.6 ends the designation
  once that player is no longer the active player, and no turn of theirs is
  under way. (b) The marker to the right inherits them, as it inherits the
  designations (CR 807.4g): that rule moves designations, not planar control.
- **Site**: `Parun.Engine.Planechase.markerlessToBottom`, proved by
  `Parun.PlanechaseSpec`'s "CR 807.4g a removed turn marker's plane goes to
  the bottom".
- **Issue**: #9166.
