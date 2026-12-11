# Which half of a split card answers for a box both halves have

- **Question**: CR 709.4 combines a split card's halves, but a power,
  toughness, loyalty, defense, intensity or vanguard box can be had only
  once. Which half answers when both print one, or when both halves'
  characteristic-defining abilities define it?
- **Rules**: CR 709.4, 208.1, 208.5, 604.3, 613.4, 613.4a, 613.7a, 613.8,
  709.4a, 709.4b, 709.4c; CR of 2026-11-06.
- **Decision**: The left half's printed box, and for two
  characteristic-defining abilities on one box, the left half's ability.
  Disjoint boxes take each half's own.
- **Rejected**: Summing, generalising CR 709.4b: that rule concatenates
  symbols, states no arithmetic, and summing doubles a characteristic both
  halves share. Ordering the two abilities by CR 613: they tie on timestamp
  (CR 613.7a), neither changes the other, and CR 613.8 falls back to
  timestamp.
- **Site**: `Parun.Engine.Card.merge2` and its `definedBox`, reached through
  `combined`. `Parun.CardSpec`'s SplitBox group proves the disjoint and
  one-half cases, and "CR 709.4 the left half answers for a box both halves
  print or define" the power and toughness boxes on Synthetic Rival Golem //
  Synthetic Rival Giant: no split printing has a creature half. "CR 709.4
  the left half answers for a loyalty both halves print", and its defense
  and starting intensity siblings, prove the `firstJust` boxes on the other
  Synthetic Rival pairs.
- **Issue**: #658, #2019.
