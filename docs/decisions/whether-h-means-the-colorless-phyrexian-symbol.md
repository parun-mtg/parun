# Whether {H} means the colorless Phyrexian symbol

- **Question**: {C/P}, on two playtest cards, "can be paid with either {C} or 2
  life" (Kozilek, Compleated). Does a card asking about {H}, as Rage Extractor
  does, mean it too?
- **Rules**: CR 107.4f, 107.4g; CR of 2026-11-06, which has no {C/P}. CR 107.4g
  makes {H} "any of the fifteen Phyrexian mana symbols", a count {C/P} is not
  in. No ruling on either card says.
- **Decision**: Yes. {C/P} is a Phyrexian mana symbol whose mana is {C}, and {H}
  is any Phyrexian mana symbol: casting Kozilek, Compleated triggers Rage
  Extractor.
- **Rejected**: Holding CR 107.4g to its fifteen: the number counts the symbols
  the rules knew, and a playtest card's rulings have the rules updated to let it
  work.
- **Site**: `Parun.Engine.ManaSymbolText.isOfKind`, proved by
  `data/scenarios/mana-symbol/rage-extractor-counts-c-p-as-a-phyrexian-mana-symbol.json`.
- **Issue**: #16808.
