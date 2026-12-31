# Whether Davriel returns the highest creature card or the highest card

- **Question**: One of Davriel, Soul Broker's offers is "Return a random creature
  card with the highest mana value from among cards in your graveyard to the
  battlefield." What does it return when a noncreature card there has a higher
  mana value than every creature card?
- **Rules**: No rule or ruling says; CR of 2026-11-06. The offer is in no Oracle
  text: Wizards published it with Jumpstart: Historic Horizons.
- **Decision**: The highest mana value is among the creature cards, so one of
  the highest of those is returned.
- **Rejected**: The highest among all the cards, which would return nothing here
  and make a big sorcery in the graveyard spoil the offer.
- **Site**: `data/cards/davriel-soul-broker.json`, proved by the scenario
  `davriel-soul-broker-returns-the-highest-mana-value-creature-card`.
- **Issue**: #16608.
