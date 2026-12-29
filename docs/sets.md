# Sets

A set is complete when `data/decks/sets/<set>/all.txt` lists it: the suite
reads every list, so its cards stay in the pool. `data/decks/sets.json` holds
each set's name and release date. What is still missing: #16376 (un-cards),
#16377 (digital-only), #16378 (playtest), #16379 (challenge decks), #16380
(draft matters) and #16381 (planes).

## Left out

The owner's calls: for good where no issue is open, and until its issue lands
otherwise. Every other card of these sets is in the pool.

| Set | Left out |
| --- | --- |
| Unlimited (2ED) | Chaos Orb, a dexterity card (#250) |
| Legends (LEG) | Falling Star, a dexterity card |
| Conspiracy (CNS), no list | 9 conspiracies; 7 cards that matter only in the draft (#16380) |
| Conspiracy: Take the Crown (CN2), no list | 11 conspiracies; 5 cards that matter only in the draft (#16380) |
| Secret Lair Drop (SLD), no list | 6 un-cards: Applejack, Blacker Lotus, Fluttershy, Pinkie Pie, Rainbow Dash and the sticker sheet (#16376) |
| The List (PLST), no list | The conspiracies Hymn of the Wilds and Iterative Analysis; Agent of Acquisitions and Cogwork Librarian, which matter only while drafting (#16380) |
| Mystery Booster 2 (MB2), no list | Its playtest cards (#16378) |
| Black Lotus Unknown Planechase (OUNK), Secret Lair Showcase Planes (PSSC) | Every plane printed only there (#16381) |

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
