# Whether a discount on a keyword's cost reaches the rest of the total

- **Question**: Catalyst Stone ("Flashback costs you pay cost {2} less"),
  Warbringer (dash), Henzie "Toolbox" Torre (blitz) and Auriok Steelshaper
  (equip) make a keyword's cost cheaper. Where that cost has less generic mana
  than the discount, does the rest come off a kicker, commander tax or an
  effect's increase (Sphere of Resistance, Suppression Field) paid with it?
- **Rules**: CR 118.7a, 118.8, 118.9d, 601.2f, 602.2b, 702.6a, 702.34a,
  702.109a, 702.152a; Memory Crystal's ruling of 2004-10-04, Warbringer's of
  2015-02-25 and Inquisitive Glimmer's of 2024-09-20; CR of 2026-11-06.
- **Decision**: No. The change applies to the keyword's cost alone, its increase
  and then its reduction, once X is announced and before anything else joins the
  total. An activation paying another cost rather than the equip cost (Kíli the
  Resourceful's {0}) is changed by nothing it has no generic mana for.
- **Rejected**: Taking the discount off the total, as CR 118.9d has a reduction
  that affects the spell do. The sentence names a cost and not a spell; CR
  118.7a confines a reduction to the generic mana of "that cost"; and Memory
  Crystal's ruling on the same wording is "Does not apply to other parts of the
  cost." No ruling says it of these four, and an equip cost is its ability's
  whole activation cost, so the reading is chosen and not forced.
- **Site**: `Parun.Engine.CostAdjustments.applyAdjustments`, on what
  `Parun.Engine.PlayerEffect.keywordCostChange` gathers. The scenarios
  catalyst-stone-takes-nothing-off-a-kicker,
  two-catalyst-stones-on-opposite-sides-leave-a-flashback-cost-as-it-is,
  warbringer-takes-nothing-off-sphere-of-resistance-s-tax,
  henzie-takes-nothing-off-sphere-of-resistance-s-tax,
  henzie-s-discount-reaches-the-x-of-a-blitz-cost,
  auriok-steelshaper-takes-nothing-off-suppression-field-s-tax and
  auriok-steelshaper-takes-nothing-off-a-cost-paid-rather-than-the-equip-cost
  prove it.
- **Issue**: #15239.
