# Whether a milled card put into a library was milled

- **Question**: Saruman of Many Colors has a reflexive ability that triggers
  "when one or more cards are milled this way". Wheel of Sun and Moon puts
  every milled card on the bottom of the library instead. Were they milled?
- **Rules**: CR 701.17a, 701.17c, 614.6, 603.12; CR of 2026-11-06. Ravenous
  Gigamole's and Tomakul Scrapsmith's 2022-10-14 rulings count a card exiled
  instead as milled. No ruling names a card that went to a library.
- **Decision**: Yes, so the ability triggers. CR 701.17c still calls a card
  that moved elsewhere "a milled card", and limits only finding it. What an
  effect may ask about such a card is
  `docs/decisions/whether-a-milled-card-hidden-in-a-library-answers.md`.
- **Rejected**: No, since the move to the graveyard never happened (CR 614.6):
  the rulings refuse that for exile, and no rule sets a library apart.
- **Site**: `data/cards/saruman-of-many-colors.json`'s mill tally. Proved by the
  scenario
  `saruman-of-many-colors-triggers-when-every-milled-card-goes-to-the-library`.
- **Issue**: #14904.
