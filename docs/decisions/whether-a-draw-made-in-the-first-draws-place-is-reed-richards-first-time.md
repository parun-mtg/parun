# Whether a draw made in the first draw's place is Reed Richards's first time

- **Question**: Alice controls Reed Richards, Smartest Man and Thought
  Reflection, and applies Thought Reflection to her first draw of the turn. Does
  Reed then replace either of its two draws?
- **Rules**: CR 614.5, 614.6, 616.1f (CR of 2026-11-06); Blood Scrivener's ruling
  on two of itself.
- **Decision**: The first of them, for five cards in all. The replaced draw never
  happens (CR 614.6), Reed has not applied yet, and the draw standing in its
  place is still the first she would make; the second comes after it.
- **Rejected**: The replaced draw spending the first time as it is proposed, for
  two cards: applying either effect first would switch the other off, where CR
  616.1f has the player go on to every effect now applicable.
- **Site**: `Parun.Engine.Event.Core.drawSeries`. Proved by the scenarios
  `thought-reflection-applied-first-leaves-reed-richards-the-first-of-its-two-draws`
  and
  `blood-scrivener-applied-first-leaves-reed-richards-the-first-of-its-two-draws`.
- **Issue**: #14007.
