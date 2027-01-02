# Which hybrid symbols are on a permanent

- **Question**: Southport Keep: "Choose a hybrid symbol on a permanent you
  control. Add one mana of each of its colors." Where on the permanent may the
  symbol be, and what do {2/W}, {C/W} and {G/U/P} add?
- **Rules**: CR 105.2c, 107.4e, 107.4f, 202.1, 207.1, 207.2a, 702.140e, 707.2;
  CR of 2026-11-06. The card has no rulings.
- **Decision**: Any hybrid symbol in its mana cost or its text box, reminder text
  included, as the permanent's copiable values and text-changing effects have
  them: a copy has the copied card's, a merged permanent those of every
  component whose abilities it has, a face-down one none. An ability an effect
  grants is written on no permanent. {2/W} and {C/W} add {W}, generic and
  colorless being no color, and {G/U/P} adds {G}{U}.
- **Rejected**: The mana cost alone, which "on a permanent" is wider than.
  Leaving out reminder text, which has no game function (CR 207.2a) but is
  printed there; CR 903.4c leaves it out of color identity by a rule of its own.
  Counting {G/U/P} as Phyrexian and not hybrid: CR 107.4f calls it a hybrid
  Phyrexian symbol.
- **Site**: `Parun.Engine.Production.hybridChoice` and
  `ProjectedCharacteristics.textSymbols`, proved by `data/scenarios/mana`'s
  `southport-keep` scenarios.
- **Issue**: #16911.
