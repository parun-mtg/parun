# What augmenting a creature is

- **Question**: Surgeon General Commander triggers "whenever you augment,
  enchant, or mutate a creature you control". Which ways of combining a card
  with a host are you augmenting it, and when do you enchant or mutate one?
- **Rules**: None: the CR has no augment, and its "enchant" (CR 702.5) and
  "mutate" (CR 702.140) name no player who does either (CR of 2026-11-06). The
  card's rulings (2020-02-29) don't say.
- **Decision**: Any effect combining a card with augment with a host augments
  that creature, and the effect's controller is who augments it: the keyword,
  Teacher's Pet, and Grusilda, Monster Masher, though there the two enter as
  one. You enchant a creature as an Aura you control becomes attached to it,
  and mutate one as a mutating creature spell you control merges with it.
- **Rejected**: The augment ability alone, since the other cards use its word,
  "combine"; and whoever owns the augment card or controls the creature, since
  "you" is the one acting.
- **Site**: `Parun.Engine.Event.Merge.merge` and
  `Parun.Engine.Event.Meld.combine`, proved by data/scenarios/augment's
  surgeon-general-commander scenarios.
- **Issue**: #16839.
