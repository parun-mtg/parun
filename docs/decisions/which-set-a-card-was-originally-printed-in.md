# Which set a card was originally printed in

- **Question**: Crux of Mirrodin destroys permanent cards "originally printed
  in" some expansions, and Sheoldred's Terror can't target a creature that was.
  Which set is a card's original one, when a promo, a duel deck or a Commander
  deck can have it on sale before or on the day of its expansion?
- **Rules**: CR 109.3, 206.3 (CR of 2026-11-06). CR 206.3a-c list the names
  first printed in three other sets, and no rule says how such a list is made.
  Neither card has a ruling.
- **Decision**: The earliest set by release day among those of MTGJSON's
  expansion, core, commander, draft innovation and starter types with an English
  printing of the card, sets sold only online left out. Sets of one day are all
  original. It goes by the card, so a permanent of a later printing counts, and a
  card of none of these sets was originally printed in no set a card names.
- **Rejected**: The earliest set of any kind, by which Wurmcoil Engine, out as a
  promo, and Kemba's Skyguard, out in a duel deck weeks before, would not be from
  Scars of Mirrodin. Leaving starter sets out, by which Magma Giant, a
  Portal Second Age card, would be from Fifth Dawn. The set of the
  permanent's own printing, since a reprint is not where a card was originally
  printed. One set of a day's several, since nothing orders them.
- **Site**: `Parun.Types.PrintingTable.originallyAmong`. Proved by
  `Parun.PrintingSpec`'s "a card was originally printed in its earliest
  expansion, core, commander, draft or starter set" and the scenarios named
  `crux-of-mirrodin-*` and `sheoldreds-terror-*`.
- **Issue**: #16878.
