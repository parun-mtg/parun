# Whether a station power multiplier raises a toughness stationer

- **Question**: Sulu, Heroic Helmsman stations "as though his power were
  tripled", and Tapestry Warden makes a creature you control with toughness
  greater than its power station "using its toughness rather than its power".
  Does a 2/5 Sulu load 5 or 6?
- **Rules**: CR 613.11, 702.184a, 702.184c; CR of 2026-11-06. Tapestry
  Warden's rulings (2025-07-25) change only the counters a stationer puts,
  comparing its real power and toughness, and say nothing of a multiplier;
  Sulu has none.
- **Decision**: 5: the multiplier raises power, which a toughness stationer
  does not count, the crew answer above.
- **Rejected**: 6, comparing the toughness with the tripled power, which reads
  the Warden's "its power" as the number it stations with; and the greater of
  the two.
- **Site**: `Parun.Engine.Quantity`'s `StationMeasure` arm, proved by the
  scenario
  `sulu-heroic-helmsman-under-tapestry-warden-stations-his-toughness-untripled`.
- **Issue**: #8538.
