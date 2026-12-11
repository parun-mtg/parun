# Whether a target drawn out of a face-down pile is revealed

- **Question**: CR 406.4 says a card drawn at random out of a face-down pile while
  casting a spell or activating an ability "isn't revealed until after that cost
  is fully paid". Its "that cost" has no antecedent for a target, and no rule orders
  a reveal. Is the card revealed at all?
- **Rules**: CR 406.4, 601.2i, 602.2b, 701.20a; CR of 2026-11-06.
- **Decision**: Yes. Once the cost is paid and the spell becomes cast (CR 601.2i),
  or the ability becomes activated (CR 602.2b), the caster reveals the drawn card
  to every player. Until then nobody sees it, the caster included.
- **Rejected**: No reveal at all, reading the sentence as forbidding only an early
  one (owner, 2026-10-21).
- **Site**: `Parun.Engine.Cast.castProposed` and
  `Parun.Engine.Activate.activateAbilityWith`, revealing what
  `Parun.Engine.Target.chooseTargets` drew; proved on Synthetic Blind Reclamation
  by `Parun.ExileSpec`'s "CR 406.4 the card drawn for a spell's target is hidden
  while it is paid for, and revealed to both seats once cast" and its activation
  twin.
- **Issue**: #2568.
