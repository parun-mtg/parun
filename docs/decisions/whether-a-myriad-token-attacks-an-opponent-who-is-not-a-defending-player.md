# Whether a myriad token attacks an opponent who is not a defending player

- **Question**: CR 702.116a's token is "attacking that player or a planeswalker
  they control", for each opponent other than defending player. Where CR 506.2a
  has the attacking player choose one defending player, the others are not. CR
  508.4 lets an effect say what a creature attacks, and CR 508.4a speaks of a
  player no longer in the game.
- **Rules**: CR 506.2a, 508.4, 508.4a, 702.116a; Warchief Giant's rulings of
  2015-11-04 are silent; CR of 2026-11-06.
- **Decision**: The token enters, not attacking, by analogy with CR 508.4a.
- **Rejected**: Attacking that player as written: it makes an attack on a player
  CR 506.2a left out of combat.
- **Site**: `Parun.Engine.Keyword`'s `myriad` and
  `Parun.Engine.Combat.putOntoBattlefieldAttacking`'s narrowing, proved by
  the scenario
  `cr-508-4a-under-attack-left-the-token-myriad-makes-for-carol-enters-not-attacking`.
- **Issue**: none.
