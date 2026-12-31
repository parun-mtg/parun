# Which opponent's library Clone Crafter picks from

- **Question**: Clone Crafter says "conjure a duplicate of a random creature
  card from an opponent's library into your hand." With two or more opponents,
  whose library is the card from?
- **Rules**: CR 608.2d, 701.9b. Conjure is Arena's and not in the CR, Arena
  deals only two-player games, and the card has no rulings; CR of 2026-11-06.
- **Decision**: Any opponent's. One card is picked at random among all the
  creature cards in all their libraries.
- **Rejected**: Having its controller choose the opponent, or randomness choose
  the opponent first. The text puts "random" before the card and offers no
  choice of player, and either reading could name an opponent whose library
  holds no creature card.
- **Site**: `Parun.Oracle.Syntax.Conjuring.fetches`, read into
  `data/cards/clone-crafter.json`. Proved by the scenario
  `clone-crafter-conjures-a-random-creature-of-any-opponents-library-castable-with-any-mana`.
- **Issue**: #16639.
