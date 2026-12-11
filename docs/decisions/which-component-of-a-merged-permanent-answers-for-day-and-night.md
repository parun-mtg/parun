# Which component of a merged permanent answers for day and night

- **Question**: A merged permanent with one double-faced component under a
  single-faced top: is it front or back face up for CR 702.145?
- **Rules**: CR 702.145b/c/e/f, 731.2e, 731.2i, 701.27h; CR of 2026-11-06.
- **Decision**: The topmost double-faced component decides. Every printed pile
  holds at most one double-faced component, since no mutate card is
  double-faced.
- **Rejected**: The topmost component, by analogy with CR 731.2e's face-down
  status, stops Cubwarden over a nightbound Werewolf turning at day. Neither front
  nor back face up, reading CR 731.2i with 701.27h, does the same. A pile with two
  double-faced components has no printing.
- **Site**: `Parun.Engine.Game.isFrontFaceUp`, proved by the scenario "CR
  731.2i/702.145c a Cubwarden over a nightbound Werewolf turns with the day and
  back with the night" (`data/scenarios/mutate/`).
- **Issue**: #5037.
