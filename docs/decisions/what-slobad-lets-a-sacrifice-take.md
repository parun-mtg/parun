# What Slobad lets a sacrifice take

- **Question**: "You can sacrifice creatures and artifacts interchangeably."
  Slobad, Actually Just Fine has no rulings. Which sacrifices take the other
  type, and what does the rest of their description ask of it?
- **Rules**: CR 109.2, 608.2d, 608.2h, 701.21a; CR of 2026-11-06.
- **Decision**: Every sacrifice its controller makes, for a cost or an effect,
  an opponent's edict included, where they pick a permanent described by the
  card type artifact or creature. Either type meets that one word, and the rest
  of the description still holds ("another", "nontoken", a color). A sacrifice
  of every creature or artifact leaves nothing to exchange, and one naming an
  object, a subtype or a token asks for neither type: those are unchanged. The
  permanent stays what it is, so a later "its power" finds none on a noncreature
  artifact (CR 107.2).
- **Rejected**: The whole description dropped for the other type, which would
  sacrifice a token to "sacrifice a nontoken creature". "Sacrifice all
  creatures" taking artifacts too: the card says "can", and its reminder text
  "one of them". The permanent counting as the type asked for, which the card
  does not say.
- **Site**: `Parun.Engine.PlayerEffect.sacrificeFilter` and
  `Parun.Engine.Replacement.sacrificesOfEvery`. Proved by the
  `slobad-actually-just-fine-*` scenarios.
- **Issue**: #16892.
