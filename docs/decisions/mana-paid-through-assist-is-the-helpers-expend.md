# Mana paid through assist is the helper's expend

- **Question**: Bob pays {7} of Alice's Charging Binox through assist. The mana
  is not Alice's to count (CR 700.14's "that player spent"). Does it count
  toward Bob's own "whenever you expend 4" (Bark-Knuckle Boxer)?
- **Rules**: CR 700.14, 702.132a, 118.3a; CR of 2026-11-06. No ruling on assist
  or expend says.
- **Decision**: Yes. CR 700.14 asks that a player "pay a cost to cast a spell"
  and counts the mana they spent "to cast spells", never that they cast the
  spell; CR 702.132a has the helper pay part of its total cost, from their own
  pool (CR 118.3a).
- **Rejected**: Only the caster expends, reading "to cast a spell" as the
  payer's own casting. Expend's rulings (2024-07-26) speak of "mana you spent to
  cast spells" with only a caster in view and do not say so.
- **Consequence**: The helper's expend is still no cast of theirs, so Veyran,
  Voice of Duality doubles it for nobody but the spell's controller
  (a-crime-or-an-expend-is-the-cast-making-it.md).
- **Consequence**: "When you spend this mana to cast a spell" (Sunken Palace)
  is met for the helper, whose copy of the caster's spell it is.
- **Site**: `Parun.Engine.Cast.castProposed`, proved by the scenario
  cost/cr-700-14-mana-bob-pays-through-assist-is-bob-s-own-expend, and
  `Parun.Engine.Cost.armSpentOnSpell`, proved by the scenario
  sunken-palace/copies-the-spell-its-controller-helps-pay-for.
- **Issue**: #14579.
