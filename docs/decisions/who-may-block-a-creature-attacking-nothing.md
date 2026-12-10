# Who may block a creature attacking nothing

- **Question**: CR 506.4c's creature, its planeswalker or battle removed from
  combat, attacks nothing but "may be blocked". CR 802.4a lets a player block
  only creatures attacking them, their planeswalker or their battle. With
  several defending players, which may block it?
- **Rules**: CR 506.4c, 509.1a, 802.2a, 802.4a, 802.4b; CR of 2026-11-06.
- **Decision**: Only the player it attacked before the removal: the
  planeswalker's controller or the battle's protector, extending CR 802.2a's
  "before it was removed from combat" by analogy.
- **Rejected**: Every defending player: it has no tie to the attack, and CR
  802.4b would then judge each player's block separately, so two players could
  block it at once. Nobody: contradicts CR 506.4c.
- **Site**: `Parun.Engine.Combat.attackersOn`, proved by
  `Parun.PlaneswalkerCombatSpec`'s "CR 802.4a once the planeswalker is gone,
  only ITS controller may block the creature attacking nothing".
- **Issue**: #2899.
