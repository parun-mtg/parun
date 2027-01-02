# Whether one creature both taps and untaps to convoke

- **Question**: Shadowmoor Draw Spell has "Untap Convoke", and Wand of the
  Worldsoul can give it convoke as well. May its caster tap a creature for one
  mana and then untap that creature for another?
- **Rules**: CR 601.2g, 601.2h, 702.51a, 702.51c; CR of 2026-11-06.
- **Decision**: No. What may be untapped to convoke is what was tapped before
  the spell's convoking began. A creature tapped for mana was, its ability
  being activated before costs are paid (CR 601.2g), so it may be untapped.
- **Rejected**: Costs are paid in any order (CR 601.2h), so the creature just
  tapped is a tapped creature like any other. Every untapped creature would
  then pay two mana, which neither ability offers alone, and the spell's payer
  would count one creature as convoking it twice.
- **Site**: `Parun.Engine.Cost.paySubstitutingReadingThen`'s `turnedOnce`;
  proved by the scenarios
  shadowmoor-draw-spell-never-taps-and-untaps-one-creature-to-convoke and
  shadowmoor-draw-spell-with-convoke-taps-two-creatures-and-untaps-two-others,
  and for mana by
  shadowmoor-draw-spell-untaps-the-creature-just-tapped-for-mana.
- **Issue**: #16877.
