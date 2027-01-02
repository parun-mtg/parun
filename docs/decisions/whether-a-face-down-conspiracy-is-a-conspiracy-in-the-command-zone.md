# Whether a face-down conspiracy is a conspiracy in the command zone

- **Question**: Tinfoil Helm triggers on damage to "a player with a conspiracy
  in their command zone". Does one whose only conspiracy has hidden agenda, and
  is still face down, count?
- **Rules**: CR 109.2, 315.2, 315.3, 315.5b, 315.7, 702.106a; CR of 2026-11-06.
  Tinfoil Helm has no rulings.
- **Decision**: Yes. CR 315.5b takes its characteristics, but the rules go on
  calling it a "face-down conspiracy card" (CR 315.7), and every player knows
  that it is one, if not which.
- **Rejected**: Reading the card type off the object, which has none, so that
  turning a conspiracy face up would change whether its owner has one.
- **Site**: `data/cards/tinfoil-helm.json`, which asks the card itself
  (`Filter.RepresentedByCard`), proved by the scenario
  `tinfoil-helm-draws-for-damage-to-a-player-with-a-conspiracy-face-down-or-up`.
- **Issue**: #16890.
