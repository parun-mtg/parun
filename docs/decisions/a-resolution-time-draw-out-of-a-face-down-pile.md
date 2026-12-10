# A resolution-time draw out of a face-down pile

- **Question**: CR 406.4 lets a player instructed to choose an exiled card
  choose a face-down pile instead, "and then a card is chosen at random from
  within that pile". Where the pile also holds cards the instruction refuses
  (Extract Power's pile of both players' cards, offered to Mind Raker's "a
  card an opponent owns"), is a refused card drawable while the effect
  resolves?
- **Rules**: CR 406.4, 608.2c, 608.2d, 601.2e (CR of 2026-11-06); no ruling
  on any processor or on Extract Power addresses it.
- **Decision**: No. The draw is the instruction's own choice made at random,
  so it ranges over the pile's cards the instruction admits, and CR 608.2d
  forbids an illegal option. An accepted "may" therefore always moves a card,
  and its "If you do" holds.
- **Rejected**: The draw over the whole pile, a refused card being no pick.
  That is the posture while casting or paying (`Target.drawFromPiles`,
  `Cost`'s `PutExiledIntoGraveyard`), where CR 601.2e reverses an illegal
  announcement; at resolution nothing reverses, so the player would accept an
  instruction that then does nothing, and Blight Herder would move one card
  where two could go.
- **Site**: `Parun.Engine.Target.onePiled`; the scenario
  `cr-406-4-mind-raker-draws-only-the-opponent-s-card-out-of-a-pile-shared-by-two-owners`.
- **Issue**: #11048.
