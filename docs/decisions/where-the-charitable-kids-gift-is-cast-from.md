# Where The Charitable Kids' gift is cast from

- **Question**: The Charitable Kids gift an opponent a card from outside the
  game, and "they may cast it without paying its mana cost". Which zone is it
  cast from, and where is it if they don't?
- **Rules**: CR 400.11, 601.2a, 608.2g, 702.174c; CR of 2026-11-06. The card has
  no ruling; its reminder text says only that the recipient owns the card.
- **Decision**: From outside the game, as Spawnsire of Ulamog has its
  controller's cards cast, so nothing that watches for a cast from exile sees
  one. Uncast, it stays outside the game as the recipient's. The gift was given
  either way.
- **Rejected**: Exiling it first, as effects that offer a cast from a library
  do: this card says nothing of exile, and would have to take an uncast card
  out of the game again.
- **Site**: `Parun.Engine.Resolve.Arms.Objects.giveFromOutsideTheGame`, proved by
  the scenarios named `the-charitable-kids-gift-carol-*`.
- **Issue**: #16874.
