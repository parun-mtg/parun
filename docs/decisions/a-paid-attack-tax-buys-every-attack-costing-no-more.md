# A paid attack tax buys every attack costing no more

- **Question**: CR 508.1d never requires a player to pay a cost to attack. Once
  a player does pay for a creature, which of its requirements must the
  declaration obey: those of every attack, only those of a free one, or those
  of an attack costing no more than the one made? CR 509.1c asks the same of a
  block. And does a declaration whose own costs the player couldn't pay count
  as one that could have been made?
- **Rules**: CR 118.3, 508.1, 508.1a, 508.1b, 508.1d, 508.1h, 508.1j, 509.1,
  509.1c, 509.1d, 509.1f; CR of 2026-11-06. Furygale Flocking's ruling
  (2026-03-20): "if there's a cost associated with that token attacking at all,
  that token has to attack the appropriate player or not attack." It settles a
  cost on every attack alike and says nothing of attacks costing different
  amounts.
- **Decision**: Those of an attack costing no more. A declaration is legal when
  no other obeys more requirements while each creature in it attacks for free or
  for no more than this declaration pays for that creature. Whole costs are
  compared, whichever permanents state them: no more generic mana, no more of
  any other symbol, no component besides. So a Galactus paying Brainwash
  attacks the player it must and not his planeswalker, may attack carol where
  bob's own Propaganda makes him cost {2} more, and may not where carol's costs
  the same {2}. Only a declaration whose whole cost the player can pay counts,
  one that can't be paid for being illegal (CR 508.1's and 509.1's preambles):
  under a Curse of the Nightly Hunt, Hollow Warrior may attack by tapping the
  Grizzly Bears that must attack too, but not by leaving home a creature it
  doesn't tap. What a quiet War's Toll is credited with is measured likewise.
- **Rejected**: Those of a free attack: a creature taxed whoever it attacks then
  has no requirement and may attack anyone, against the ruling. Those of every
  attack: the player would have to pay Propaganda's {2} on top of Brainwash's
  {3} or keep the creature home, which the cost clause denies. Comparing the
  taxing permanents instead of the amounts: two Propagandas asking the same {2}
  would excuse the requirement, though every attack costs that much. Counting an
  attack nobody could pay for: a creature whose cost taps another that must
  attack could then never attack.
- **Site**: `Parun.Engine.Combat.attackCeilingGiven` and
  `blockCeilingGiven`, comparing by `tollWithin` and paying by
  `attackAffordable` and `blockTollsPayable`; proved by the scenarios
  `cr-508-1d-a-galactus-paying-brainwash-attacks-bob-and-not-his-jace`,
  `cr-508-1d-a-galactus-paying-brainwash-may-attack-carol-where-bobs-propaganda-costs-more`,
  `cr-508-1d-a-galactus-paying-carols-propaganda-attacks-bob-behind-his-own`,
  `cr-509-1c-a-piker-paying-oppressive-rays-blocks-the-prized-unicorn-and-not-the-bears`,
  `cr-508-1d-a-hollow-warrior-attacks-by-tapping-a-creature-that-must-attack`,
  `cr-508-1d-a-hollow-warrior-under-wars-toll-attacks-by-tapping-the-other-creature`
  and `cr-509-1c-a-hollow-warrior-blocks-by-tapping-a-creature-that-must-block`.
- **Issue**: #15585, #15806.
