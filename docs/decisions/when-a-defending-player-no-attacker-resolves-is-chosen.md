# When a defending player no attacker resolves is chosen

- **Question**: When an ability's "defending player" has no attacking creature
  to resolve it and several players defend, CR 802.2a has its controller choose
  one, but not when: as the ability is put on the stack, or as it resolves?
- **Rules**: CR 506.2, 508.5a, 603.3d, 608.2d, 802.2a; CR of 2026-11-06.
- **Decision**: As it resolves, alongside the other choices its effects offer
  (CR 608.2d). A choice made through the ability's targets (Yare) is still made
  as they are chosen.
- **Rejected**: As it is put on the stack: CR 603.3d lists the choices made
  then, and this is not among them; committing early would bind a choice before
  responses the controller could still see, and could name a player who has
  left by resolution.
- **Site**: `Parun.Engine.Resolve.chooseDefendingPlayer`, proved by the
  scenario `kusari-gama-s-controller-chooses-the-defending-player-when-several-defend`.
- **Issue**: #12247.
