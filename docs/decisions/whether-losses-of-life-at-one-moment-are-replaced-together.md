# Whether losses of life at one moment are replaced together

- **Question**: One player loses life several times in one event, 4 for each of
  Rottenmouth Viper's blight counters. Is each loss its own event to a
  replacement effect, or all of them one? It shows with Enduring Angel at 4 life
  and two counters, which transforms twice and shows its front again, or once.
  Gains ask the same: Seeds of Innocence destroying three artifacts of one player
  under Leyline of Hope, or beside Ajani's Pridemate.
- **Rules**: CR 614.5, 614.6, 608.2f; Rottenmouth Viper's rulings of 2024-07-26,
  "all of the actions occur simultaneously" and "loses 4 life the appropriate
  number of times"; CR of 2026-11-06.
- **Decision**: A replacement effect meets one loss of the whole amount, once.
  Where what it leaves still divides into the losses the instruction made, each
  is a loss of its own to a trigger: Exquisite Blood triggers for each counter.
  Gains follow: Leyline of Hope adds 1 once, and Ajani's Pridemate triggers for
  each artifact. An amount gained "for each" of something (Benediction of Moons)
  is one gain by their rulings of 2024-09-20 and 2024-11-08, so card data writes
  one counted `GainLife`, and each lifelink source is its own event (CR 702.15e).
- **Rejected**: Proposing each loss by itself, which gives one effect two
  opportunities over one simultaneous event; and recording one loss for the
  whole, which the second ruling's "number of times" speaks against. Damage is
  recorded as one loss by rulings of its own (`Parun.Engine.Damage.processDamage`).
- **Site**: `Parun.Engine.Resolve.Common.loseTogether`, proved by the scenarios
  `rottenmouth-viper-transforms-enduring-angel-once-for-two-blight-counters` and
  `exquisite-blood-triggers-for-each-of-rottenmouth-viper-s-losses`; and
  `gainTogether` beside it, by
  `seeds-of-innocence-under-leyline-of-hope-is-one-life-gain-for-three-artifacts`
  and `ajani-s-pridemate-triggers-for-each-of-seeds-of-innocence-s-gains`.
- **Issue**: #14994, #15265.
