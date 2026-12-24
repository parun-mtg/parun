# Whether a milled card hidden in a library answers

- **Question**: Yawgmoth's Testament puts the instant Aberrant Researcher
  milled on the bottom of its owner's library, unrevealed. May "if an instant
  or sorcery card was milled this way" still ask what the card was?
- **Rules**: CR 701.17c, 701.9c, 614.6, 400.7j, 400.2; CR of 2026-11-06.
  Aberrant Researcher's ruling (2016-04-08): if a replacement effect puts the
  card in "a zone other than your graveyard", it still transforms if the card
  was an instant or sorcery card. The ruling names no library and no
  unrevealed card, and excepts neither.
- **Decision**: Yes, revealed on its way or not, for an effect, a cost or a
  trigger: a question about a milled card asks what it was, wherever it went,
  as it was milled wherever it went
  (`docs/decisions/whether-a-milled-card-put-into-a-library-was-milled.md`).
  It still cannot be taken "from among" the milled cards, which needs a public
  zone (CR 701.17c). A discard keeps CR 701.9c
  (`docs/decisions/whether-a-hidden-discard-is-a-nonland-card.md`).
- **Rejected**: Only if it was revealed, by analogy with CR 701.9c: that rule
  is about discards, CR 701.17 has no counterpart, and the ruling excepts no
  zone. No for both, reading CR 701.17c's "find" as covering every question:
  the ruling answers one without finding the card.
- **Site**: `Parun.Engine.Count.arrivedFindable`, whose
  `Parun.Engine.Count.wasMilled` admits every milled card. Proved by the
  scenarios
  `aberrant-researcher-transforms-for-an-instant-yawgmoths-testament-hid`,
  `gorging-vulture-gains-life-for-cards-yawgmoths-testament-hid`,
  `glowing-one-gains-life-for-a-milled-card-yawgmoths-testament-hid`,
  `old-rutstein-makes-an-insect-for-a-card-yawgmoths-testament-hid`,
  `grindstone-repeats-when-the-second-milled-card-is-one-yawgmoths-testament-hid`,
  `old-rutstein-makes-an-insect-for-a-milled-darksteel-colossus` and
  `charmed-pendant-adds-mana-for-a-card-wheel-of-sun-and-moon-revealed`.
- **Issue**: #14906, #15622.
