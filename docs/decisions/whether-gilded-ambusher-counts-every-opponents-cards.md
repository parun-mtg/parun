# Whether Gilded Ambusher counts every opponent's cards

- **Question**: Gilded Ambusher says "each opponent exiles a nonland, nontoken
  permanent they control and a random nonland card from their library, then
  Gilded Ambusher deals damage to them equal to the total mana value of the
  cards exiled this way." With two opponents, is each dealt damage for their own
  two cards or for all four?
- **Rules**: CR 608.2c, CR 608.2e; CR of 2026-11-06. The card is digital-only and
  has no rulings, and Arena seats two players.
- **Decision**: Their own two. "They", "their" and "them" are each opponent in
  turn, so "the cards exiled this way" are the ones that opponent exiled.
- **Rejected**: All of them, which would make each opponent pay for what the
  others controlled.
- **Site**: `Parun.Oracle.Syntax.PhraseBook`'s entry and
  `data/cards/gilded-ambusher.json`, proved by the scenario
  `gilded-ambusher-costs-each-opponent-two-cards-and-that-much-life`.
- **Issue**: #16722.
