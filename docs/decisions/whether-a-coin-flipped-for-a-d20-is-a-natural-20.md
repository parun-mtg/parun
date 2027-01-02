# Whether a coin flipped for a d20 is a natural 20

- **Question**: Pokey, the Scallywagg flips a coin for the d20 Kharis & the
  Beholder rolls, and it comes up heads. Is the result "a natural 20"?
- **Rules**: CR 706.2, 614.6; Pokey's ruling has the ability see "the result of
  the roll as 20", and every other effect see a coin flip; CR of 2026-11-06.
- **Decision**: No. The result is 20, so Kharis's first bullet reads it, but
  CR 706.2's natural result is the number on the top face of a die, and
  Critical Hit's reminder text calls a natural 20 "a roll that displays 20 on
  the die". No die was rolled.
- **Rejected**: Yes, as an unmodified result of 20: it reads "natural" as
  "unmodified", where CR 706.2 defines it by a die's face.
- **Site**: `Parun.Types.ThrownDie.natural`, which
  `Parun.Engine.Resolve.Effect.throwSettled` and `proposeDice` fill, proved by
  the scenarios `kharis-and-the-beholder-copies-nothing-for-pokey-s-heads` and
  `kharis-and-the-beholder-copies-nothing-for-heads-on-a-reroll`.
- **Issue**: #16858.
