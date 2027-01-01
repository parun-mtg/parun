# Whether a discard compares with no discard

- **Question**: The River Warlock looks at the defending player's hand "if you
  discarded a card with equal or greater mana value than the card that player
  discarded". That player's Tamiyo, Collector of Tales kept them from
  discarding, so there is no such card. Is the condition met?
- **Rules**: CR 608.2c, 609.3, 701.9c, 202.3; no rulings (searched
  2027-01-01); CR of 2026-11-06.
- **Decision**: No. The comparison names two cards, and fails where either is
  missing: you discarded none, or they did. A card Library of Leng hid has no
  defined mana value (CR 701.9c), so it is no card to compare with either.
- **Rejected**: Reading the missing card's mana value as 0, which any discard
  matches: CR 202.3 gives 0 to an object with no mana cost, not to no object.
  Following
  `docs/decisions/whether-an-undefined-mana-value-rivals-the-greatest.md`,
  which leaves an undefined value out: that card asks for the greatest among
  the cards there are, and this one for a second card.
- **Site**: `data/cards/the-river-warlock.json`, whose condition counts the
  defending player's discard as well as comparing. Proved by `data/scenarios`'
  `the-river-warlock-exiles-nothing-when-the-defending-player-discards-nothing`
  and
  `the-river-warlock-exiles-nothing-for-a-discard-library-of-leng-hid`.
- **Issue**: #16811.
