# What a creature's printed power and toughness are

- **Question**: Finally! Left-Handed Magic Cards sets each creature's base
  power to "its printed toughness" and its base toughness to "its printed
  power". What are they for a creature printed with a star, and for a copy or a
  token?
- **Rules**: CR 208.2a, 613.2, 613.4a, 613.4b, 707.2; no ruling; CR of
  2026-11-06.
- **Decision**: Its copiable values, with a characteristic-defining ability's
  star filled in: the power and toughness it has as layer 7a ends, before any
  effect that sets, counts or modifies them.
- **Rejected**: (a) The literal text, with a star as 0: Tarmogoyf would die
  under the plane, and CR 208.2a gives the star a value everywhere. (b) The
  card's own values under a copy effect: a Clone prints 0/0, and a token prints
  nothing.
- **Site**: `Parun.Engine.Projection.stampPrinted`, proved by the scenario
  "Finally, Left-Handed Magic Cards swaps each creature's printed power and
  toughness and nothing put on it since".
- **Issue**: #16381.
