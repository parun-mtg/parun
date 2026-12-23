# Whether losing or ignoring a landwalk reaches its snow kind

- **Question**: Urborg makes a creature lose swampwalk, and Quagmire lets
  creatures with swampwalk be blocked as though they didn't have it. Does
  either reach snow swampwalk (Legions of Lim-Dûl)?
- **Rules**: CR 702.14a, 702.14c, 613.1f; CR of 2026-11-06. Merfolk Assassin's
  ruling (2006-10-15), "Can target a creature with snow islandwalk", settles
  only an effect that looks for a creature with the landwalk.
- **Decision**: Both reach it. The ruling makes snow islandwalk a kind of
  islandwalk, and a creature that has lost swampwalk, or is treated as though
  it lacked it, cannot still have a kind of it. One way only: islandwalk is not
  snow islandwalk, and a landwalk naming no land type (nonbasic, artifact) is
  no kind of one that does.
- **Rejected**: Only the landwalk written the same way. CR 702.11e and 702.22b
  say outright that losing hexproof or banding takes their narrower forms, and
  CR 702.14 is silent; but a creature would then be found by "with swampwalk"
  straight after losing swampwalk.
- **Site**: `Parun.Engine.Keyword.landwalkIsKindOf`, read by
  `leftAfterLosing` and `Parun.Engine.Combat.landwalkAllowsGiven`. Proved by
  the scenarios `urborg-takes-snow-swampwalk-with-swampwalk` and
  `quagmire-lets-a-snow-swampwalker-be-blocked`.
- **Issue**: #14664.
