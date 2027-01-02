# What changing an artist or an expansion symbol changes

- **Question**: Brushstroke Paintermage changes a permanent's artist, and
  Greater Morphling its own artist or expansion symbol. What of a permanent
  sees the change?
- **Rules**: CR 109.3, 206.1, 611.2, 613.7, 707.2 (CR of 2026-11-06): neither is
  a characteristic, so no layer applies the change and no copy takes it, and the
  symbol says which set a card is from. Neither card has a ruling.
- **Decision**: The chosen artist, or the chosen set's symbol, replaces what the
  printing has, the latest effect standing, on a token too, which has none. Only
  a question of the artist or the expansion symbol sees it: the permanent is
  still from the set it was printed in, with its collector number, year, rarity
  and illustration.
- **Rejected**: The card being of the chosen set in every way: Greater Morphling
  says the symbol alone becomes another. A token left without an artist:
  Brushstroke Paintermage targets any permanent.
- **Site**: `Parun.Engine.Game.printedChanges` and
  `Parun.Engine.Filter.changedOr`. Proved by the scenarios
  `brushstroke-paintermage-changes-the-artist-of-a-card-or-a-token-until-end-of-turn`
  and `greater-morphling-s-expansion-symbol-becomes-the-chosen-set-s`.
- **Issue**: #16906.
