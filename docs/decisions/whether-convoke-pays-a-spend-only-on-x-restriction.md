# Whether convoke pays a spend-only-on-X restriction

- **Question**: Does "Spend only colored mana on X. No more than one mana of
  each color may be spent this way" (Emblazoned Golem; likewise "Spend only
  black mana on X") stop convoke, improvise or delve paying part of X, and
  does its one-of-each-color limit cap an X paid that way?
- **Rules**: CR 107.4b, 601.2h, 702.51a, 702.66a, 702.126a; CR of 2026-11-06.
- **Decision**: Neither. X is generic mana in the total cost (CR 107.4b), each
  keyword pays generic mana "rather than pay that mana", and the restriction
  speaks only of mana spent. Under Chief Engineer, any creature convokes the
  Golem's X, and an X of six is five colors of mana and one convoked creature,
  or six convoked creatures.
- **Rejected**: The restriction as a demand that X be paid with mana, so no
  substitute reaches it: nothing in CR 702.51a excepts a confined generic
  mana. And each mana of X as the colored mana it must be, so convoke would
  tap only a creature of that color and stop at five: the colors confine
  what is spent, not the symbol, which stays generic.
- **Site**: `Parun.Engine.Keyword.manaSubstitutesFor`'s `ManaSymbol.ConfinedX`
  arms and `Parun.Engine.Cost.splitX`; proved by the scenarios
  emblazoned-golem-with-granted-convoke-convokes-x-with-any-creature,
  emblazoned-golem-with-granted-convoke-convokes-an-x-of-six,
  emblazoned-golem-with-granted-convoke-spends-five-colors-and-convokes-a-sixth-on-x
  and emblazoned-golem-with-chief-engineer-tapped-refuses-a-sixth-mana-on-x--control.
- **Issue**: none.
