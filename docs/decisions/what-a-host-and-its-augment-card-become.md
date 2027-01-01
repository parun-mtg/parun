# What a host and its augment card become

- **Question**: Augment combines a card with a host creature, and no CR rule
  says what the one creature's characteristics are, its name above all.
- **Rules**: None: the CR has no augment (CR of 2026-11-06). Unstable's
  rulings (2018-01-19) say it can change the name, card types, subtypes, rules
  text and power/toughness, may have multiple colors, and that what the
  augment card covers doesn't count. CR 731.2 is the nearest shape, a merge.
- **Decision**: Copiable values, set as the cards combine. Power and toughness
  are the sums. Supertypes and card types are the augment card's, so it is a
  host no longer; subtypes and colors are both cards'; mana cost and mana value
  the host's. The augment card's half ability takes the body of the host's
  "When this creature enters" ability, which goes; every other ability stays,
  augment itself among them. The name is the augment card's followed by the
  host's less its first word, a space between unless the first ends in a hyphen
  ("Monkey-Kitten", "Steam-Powered Kitten").
- **Rejected**: A name of both cards' whole names, since what is covered
  doesn't count. Where a host's picture divides is in no card data, so the
  division after the first word is assumed.
- **Site**: `Parun.Engine.Projection.View.withAugment`, proved by
  data/scenarios/augment.
- **Issue**: #16837.
