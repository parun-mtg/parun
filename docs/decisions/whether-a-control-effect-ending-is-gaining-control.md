# Whether a control effect ending is gaining control

- **Question**: Guardian Beast says "other players can't gain control of"
  the artifacts it protects. When a control effect over such an artifact
  ends (Aladdin leaving), the artifact would go back to its default
  controller (CR 110.2). Is that player "gaining control", which the
  prohibition forbids? And does a static control grant (Steal Artifact) that
  the prohibition suppresses take hold once the protection lapses?
- **Rules**: CR 101.2, 110.2, 611.2c, 611.3a, 613.1b, 701.54a, 702.95e; CR
  of 2026-11-06.
- **Decision**: Yes to both. Any change of controller away from the
  protecting permanent's controller is forbidden, an ending included: the
  artifact stays until the protection lapses (the Beast taps), then goes
  home. A static grant is suppressed while the artifact is protected and
  resumes once it is not (CR 611.3a). A resolution's control effect aimed at
  a protected artifact is never created (CR 611.2c), so it does not take
  hold later.
- **Rejected**: Reading "gain control" as only an effect beginning: CR
  702.95e and CR 701.54a call a borrowed permanent going home "another player
  gains control", and the
  `zidane-tantalus-thief-steals-a-creature-and-makes-a-treasure-when-it-goes-home`
  scenario already reads it so. Archetype of Imagination's 2014-02-01 rulings
  read its "can't have or gain" the same way for a static grant.
- **Site**: `Parun.Engine.Projection.View.controllerOfGiven`, held to
  `Snapshots.controlBarred`, never for a player who has left (CR 800.4a);
  proved by the scenarios
  `guardian-beast-holds-an-artifact-whose-control-effect-ends-until-it-taps`,
  `guardian-beast-buries-auras-cast-onto-its-artifacts-and-keeps-them-from-steal-artifact`,
  `guardian-beast-holds-nothing-for-a-player-who-concedes` and, for a
  suppressed static grant resuming,
  `guardian-beast-holds-a-steal-artifact-freed-of-confiscate-from-its-artifact-until-it-taps`.
- **Issue**: #13847.
