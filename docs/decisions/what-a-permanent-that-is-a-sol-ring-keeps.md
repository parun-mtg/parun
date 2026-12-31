# What a permanent that "is a Sol Ring" keeps

- **Question**: Ensoul Ring says "Enchanted permanent is a Sol Ring. (It's no
  longer anything else.)" Is it a copy of the card Sol Ring?
- **Rules**: CR 612.8, 613.1, 707.1, 707.2; CR of 2026-11-06. Scryfall lists
  no rulings.
- **Decision**: No. Its name, types, supertypes, colors and abilities become
  Sol Ring's, each in its own layer, by the Aura's timestamp. Its mana cost is
  its own, so its mana value doesn't change.
- **Rejected**: A copy effect (CR 707.1), in layer 1, which would set the mana
  cost too: the card never says "copy", and the wording is Song of the Dryads'
  "is a colorless Forest land".
- **Site**: `data/cards/ensoul-ring.json`, proved by the scenario
  `ensoul-ring-makes-a-legendary-creature-a-plain-sol-ring`.
- **Issue**: #16710.
