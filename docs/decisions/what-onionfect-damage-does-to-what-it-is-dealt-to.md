# What onionfect damage does to what it is dealt to

- **Question**: The Vegetable Car's onionfect "deals damage in the form of
  giving you Food tokens". Does the damage also cost life, loyalty or defense,
  or stay marked on a creature, and is each recipient's share a creation of its
  own?
- **Rules**: CR 120.3, 120.3a-f, 702.15e; CR of 2026-11-06. No rule covers
  onionfect, squirrellink or proliferatelink.
- **Decision**: The Foods stand in for the life loss, the marked damage and the
  counters removed, as infect's reminder text words its own counters. The
  damage is still dealt, and its other results (lifelink, toxic, infect's and
  wither's counters) still happen. Onionfect, squirrellink and proliferatelink
  each act once for each source's damage at one time, as CR 702.15e has
  lifelink, and the tokens are an effect's (CR 609.1), so Doubling Season
  doubles them.
- **Rejected**: Foods beside the ordinary results, which "in the form of" does
  not say. One creation for each recipient, which gives Peregrin Took a Food for
  each blocker. Tokens a rule makes, as CR 120.3's own counters are: no rule
  says to make these.
- **Site**: `Parun.Engine.Damage`'s `markCreature`, `counterLossOf` and
  `payLinks`, and `Parun.Engine.Count.costsLife`
  (`data/scenarios/the-vegetable-car-deals-a-player-damage-as-food-alone.json`,
  `the-vegetable-car-marks-no-damage-and-makes-its-food-once-for-two-blockers.json`,
  `the-vegetable-car-removes-no-loyalty.json`).
- **Issue**: #16855.
