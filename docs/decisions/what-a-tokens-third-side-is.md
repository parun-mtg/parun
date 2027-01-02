# What a token's third side is

- **Question**: Incubation Triformer transforms a transformed Phyrexian token
  "into a third side that's a 3/3 Phyrexian Horror artifact creature". What
  does transforming that token again do, by the Triformer or by another effect?
  Is it still a transformed permanent, and what does a copy of it have?
- **Rules**: CR 701.27a, 701.27d, 701.27h, 707.2, 707.8a (CR of 2026-11-06). A
  double-faced token has two faces, and no rule or ruling speaks of a third.
- **Decision**: The third side is the last. Turning to it is a transformation;
  from it the token turns to nothing, so transforming it again does nothing and
  triggers nothing. Its front face is down, so it is a transformed permanent
  still, and a legal target. A copy, token or not, copies the side it shows and
  has no other.
- **Rejected**: Turning on to the front face, or back and forth between two of
  the three: the card names no side after the third, and an Incubator would
  come round to its own ability to transform. A second third side from a second
  activation: "a third side" is one. A token copy with all three sides (CR
  707.8a speaks of both faces of a double-faced permanent, and this is no
  longer one of two).
- **Site**: `Parun.Engine.Game.withThirdSide`, `Parun.Engine.Card.nextFace` and
  `Parun.Engine.Event.Copy.copiedTokenCard`, proved by the scenarios
  `incubation-triformer-turns-a-phyrexian-token-to-a-third-side-once` and
  `incubation-triformer-gives-a-token-copy-a-third-side-whose-copy-has-that-side-alone`.
- **Issue**: #16870.
