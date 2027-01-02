# Whether a commander kept secret has its characteristics

- **Question**: Command From the Shadows keeps each commander "face down and
  secret" in the command zone. Does an ability that works from there, such as
  eminence, work meanwhile, and who learns of the card when it leaves without
  being cast face up?
- **Rules**: CR 315.5b, 315.7, 406.3a, 702.106e, 708.2, 903.3, 903.4a, 903.8; no
  ruling; CR of 2026-11-06.
- **Decision**: As a face-down conspiracy, it has no characteristics, so none of
  its abilities works, and its owner alone may look at it. It is still their
  commander, with the color identity settled before the game. Its owner casts it
  as usual, turning it face up just before they announce that, as CR 406.3a does
  in exile. It is revealed to every player as it leaves the command zone any
  other way, cast face down included, as its owner leaves the game, and as the
  game ends.
- **Rejected**: Abilities working while hidden: the other players could not
  check them, and using one would tell them the card. Leaving unseen: nobody
  could then check that it was the commander.
- **Site**: `Parun.Engine.Commander.isSecret` and its readers, and
  `Parun.Types.FaceDownState.defaultFor`, proved by the scenarios
  `commander/a-secret-commanders-eminence-does-nothing-until-it-is-revealed`,
  `commander/a-secret-commander-cast-face-down-is-revealed-first` and
  `commander/a-secret-commander-is-revealed-as-its-owner-leaves-the-game`.
- **Issue**: #16888.
