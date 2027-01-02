# What an expansion symbol is, and which set may be chosen

- **Question**: Symbol Status counts the different expansion symbols among
  permanents, and World-Bottling Kit has its controller choose a Magic set and
  exiles what has its symbol. When are two symbols the same, and which sets are
  there to choose?
- **Rules**: CR 109.3, 206.1, 206.2, 206.5 (CR of 2026-11-06): the symbol says
  which set a card is from, its color only the rarity, and the full list is on
  Magic's website. No rule says what a promotional card's is. Neither card has a
  ruling.
- **Decision**: One set code of MTGJSON's is one expansion symbol, so a
  prerelease card, whose code is its promotional set's, has another than its
  set's cards, and a card of The List has The List's. Any set in
  `data/printings.json` may be chosen, by its name, whether or not a card in the
  game is from it.
- **Rejected**: The symbol as drawn, which some sets share and early core sets
  lack (CR 206.2): the table doesn't say. Only the sets of cards in the game:
  the card names no such limit, and the list would tell a player what hidden
  cards are.
- **Site**: `Parun.Engine.Filter.expansionSymbols` and
  `Parun.Types.PrintingTable.choosable`. Proved by the scenarios
  `symbol-status-counts-a-promo-set-as-a-symbol-of-its-own` and
  `world-bottling-kit-exiles-the-chosen-sets-permanents-but-basic-lands`.
- **Issue**: #16879.
