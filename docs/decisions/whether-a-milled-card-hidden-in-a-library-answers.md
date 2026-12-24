# Whether a milled card hidden in a library answers

- **Question**: Old Rutstein mills Darksteel Colossus, which is revealed and
  shuffled into its owner's library instead, or Yawgmoth's Testament puts the
  milled card on the bottom unrevealed. May "if a creature card is milled this
  way" still ask what the card was?
- **Rules**: CR 701.17c, 701.9c, 400.7j, 400.2, 701.20a; CR of 2026-11-06. No
  ruling names a milled card that went to a library.
- **Decision**: Only if it was revealed on its way, as CR 701.9c has it for a
  discard. An unrevealed one answers no question about a characteristic,
  "nonland" included, for an effect or a trigger
  (`docs/decisions/whether-a-hidden-discard-is-a-nonland-card.md`), though it was
  still milled
  (`docs/decisions/whether-a-milled-card-put-into-a-library-was-milled.md`).
  Neither can be taken "from among" the milled cards, which needs a public zone
  (CR 701.17c).
- **Rejected**: No for both, reading CR 701.17c's "find" as covering every
  question: everyone saw the revealed card, and asking what it was does not
  find it. Yes for both: nobody saw the unrevealed card, and CR 701.9c undefines
  the same card discarded.
- **Site**: `Parun.Engine.Count.findableAfterMove` and
  `Parun.Engine.Count.answersOf`, read by
  `Parun.Engine.Resolve.Arms.Zones.mill` and
  `Parun.Engine.Event.Binding.admittedMilled`. Proved by the scenarios
  `old-rutstein-makes-an-insect-for-a-milled-darksteel-colossus`,
  `old-rutstein-makes-nothing-for-a-card-yawgmoths-testament-hid`,
  `gorging-vulture-gains-nothing-for-cards-yawgmoths-testament-hid`,
  `glowing-one-gains-nothing-for-a-milled-card-yawgmoths-testament-hid` and
  `charmed-pendant-adds-mana-for-a-card-wheel-of-sun-and-moon-revealed`.
- **Issue**: #14906.
