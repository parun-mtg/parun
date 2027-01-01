# Sets

A set is complete when `data/decks/sets/<set>/all.txt` lists it: the suite
reads every list, so its cards stay in the pool. `data/decks/sets.json` holds
each set's name and release date. `docs/missing-cards.md` lists every card still
out of the pool, complete set or not.

## Unfiled leads

What an audit or unit noted and nobody filed. None was verified against a
board unless it says so, and the code may have moved since: check one before
acting on it, and delete it here once it is settled.

- An optional cost is offered only if payable at announcement, though a mana
  ability drawing a card during payment could make it payable (#7165).
- An offered cast may not be offered when only paying Phyrexian mana with life
  makes it affordable (#7922).
- An optional connive is offered to a player who can't draw; no ruling
  (#7194).
- `TransformR` effects queued on the day/night settle road drain after that
  pass's state-based actions; no card produces one (#7660).
- `Replacement.halfLeft`'s tally keying across a batch, shared with `floorLeft`
  and `ceilingLeft`, is suspect (#11338).
- A repeated refused answer to an uncapped search is taken as it stands
  (#12190).
- Filling All Suns' Dawn's targets, one card can take two slots, against CR
  601.2c; no game state differs (#12333).
- Runesword's "deals damage after resolution only" reads
  `DealtDamageThisTurn`, so earlier damage that turn counts too (#13734).
- `ChooseDiscard` lists every nonland card, so picking two differently named
  ones fails payment and reverses the activation (#11308).
- `Count.boundRead` may over-count (#8368).
- Lapsed `While` rows apply on the non-player carriers until the sweep
  (#11971).
- A scenario's scripted answer that no prompt asked for may not fail (Magic
  Origins, #5798).
- Nothing proves: a teammate's planeswalker or battle attacked by Tromokratis
  (#11199), Eldrazi Temple's `activations` half (#11537), Liege of the Tangle's
  per-land expiry (#11510), Surgical Extraction's basic-land exclusion
  (#11456).
