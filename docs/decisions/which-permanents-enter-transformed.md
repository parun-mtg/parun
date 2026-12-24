# Which permanents enter transformed

- **Question**: Corruption of Towashi triggers as a permanent "enters
  transformed". Does a modal double-faced card, played, cast or put onto the
  battlefield with its back face up, do so? Does a permanent whose spell was
  cast transformed, or a token copying a transformed permanent?
- **Rules**: CR 701.27a, 701.27h, 701.27j, 702.145b, 702.146b, 707.8a, 712.1,
  712.3, 712.9, 712.10, 712.11a (CR of 2026-11-06). No rule defines the phrase.
  Corruption of Towashi's rulings of 2023-04-14 let only a transforming
  double-faced permanent enter transformed, with its back face up, and say
  that a modal one can't "even if they enter with their back faces up".
- **Decision**: A nonmodal double-faced permanent that enters with its back
  face up enters transformed, by whatever road. A modal one does only where an
  effect has it enter "transformed" (CR 712.11a, or a replacement such as
  daybound's); played as a land, resolving from a spell or copied by a token,
  it does not. A melded permanent never does.
- **Rejected**: Any "transformed permanent" (CR 701.27h), which the ruling
  refutes for a modal land played as its back face. No modal card at all, the
  ruling's letter: CR 712.11a now has any double-faced card enter
  "transformed", and CR 712.3 lets modal cards transform. Leaving out a spell
  cast transformed, since CR 712.10 does not use the word: the ruling asks
  only for a transforming permanent with its back face up.
- **Site**: `Parun.Engine.Game.entersTransformed`. Proved by the scenarios
  `corruption-of-towashi-ignores-a-modal-double-faced-permanent-played-or-cast-back-face-up`,
  `corruption-of-towashi-draws-for-a-modal-double-faced-card-returned-transformed`,
  `corruption-of-towashi-draws-for-a-spell-cast-transformed` and
  `corruption-of-towashi-draws-for-a-token-copying-a-transformed-permanent-but-not-a-modal-one`.
- **Issue**: #15547.
