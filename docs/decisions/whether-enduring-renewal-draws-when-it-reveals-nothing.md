# Whether Enduring Renewal draws when it reveals nothing

- **Question**: Enduring Renewal replaces a draw with "reveal the top card of
  your library instead. If it's a creature card, put it into your graveyard.
  Otherwise, draw a card." With an empty library nothing is revealed. Does
  "Otherwise" still draw, losing the game by CR 704.5b?
- **Rules**: CR 614.11, 609.3, 608.2c, 121.4, 704.5b; CR of 2026-11-06. The
  card's rulings do not address an empty library. Vexing Arcanix's ruling
  (2004-10-04) does for "If that card has the chosen name ... Otherwise": with
  no cards in the library "the effect does nothing".
- **Decision**: Yes. CR 614.11 applies the replacement to a draw from an empty
  library, CR 609.3 reveals as much as possible (nothing), and "it's a creature
  card" is false with no card, so the "Otherwise" instruction runs: a draw
  attempted from an empty library (CR 121.4). So too for Candles of Leng,
  Chaos Harlequin, Paroxysm and Thrasios, Triton Hero. Vexing Arcanix follows
  its own ruling, which is about that card alone.
- **Rejected**: No draw, nothing being revealed: it reads "Otherwise" as "if
  it's a noncreature card", a condition the card does not print, and lets the
  enchantment shield its controller from decking. Vexing Arcanix's ruling
  reads its own "Otherwise" so, but explore's rulings run its "Otherwise" (CR
  701.44a) with no card revealed.
- **Site**: `data/cards/enduring-renewal.json`'s Draw, whose quantity is 1
  minus the count of revealed creature cards rather than the count of revealed
  noncreature cards, and the "Otherwise" clauses of
  `data/cards/candles-of-leng.json`, `chaos-harlequin.json`, `paroxysm.json`
  and `thrasios-triton-hero.json`, each asking for exactly 0 matching cards.
  Proved by the scenarios
  `enduring-renewal-draws-from-an-empty-library-when-nothing-is-revealed`,
  `candles-of-leng-draws-from-an-empty-library-when-nothing-is-revealed`,
  `chaos-harlequin-gets-plus-two-power-when-the-library-is-empty` and
  `paroxysm-pumps-the-creature-when-its-controllers-library-is-empty`.
- **Issue**: #12082, #15600.
