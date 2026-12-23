# Whether a hidden discard is a nonland card

- **Question**: Library of Leng puts a discarded Grizzly Bears on top of its
  owner's library unrevealed. Was "a nonland card" discarded, for connive,
  recruit, or a trigger such as Waste Not's "a noncreature, nonland card"?
- **Rules**: CR 701.9c, 109.3, 701.50a, 701.70a; Library of Leng's rulings
  (none on the case, searched 2026-12-23); CR of 2026-11-06.
- **Decision**: No. Its card types are undefined (CR 701.9c), and an undefined
  type answers "nonland" no more than it answers "land", so no Filter asking a
  characteristic matches it. One asking none does: "a card", or "another
  card".
- **Rejected**: "Nonland" as the plain negation of "land", true of a card with
  no defined type: the same discard would be neither a land card nor a
  creature card and yet a nonland one, and counts already pass it over
  (Kroxa, Titan of Death's Hunger). Reading the hidden card's printed types:
  CR 701.9c forbids it.
- **Site**: `Parun.Engine.Count.answersOf`, for triggers, and
  `Parun.Engine.Count.findableAfterMove`, for connive and recruit. Proved by
  `data/scenarios`' `hypnotic-grifter-gets-no-counter-for-a-card-library-of-leng-hid`,
  `patient-instructor-recruits-no-soldier-for-a-card-library-of-leng-hid` and
  `waste-not-gives-nothing-for-a-card-library-of-leng-hid-but-megrim-triggers`.
- **Issue**: #14649.
