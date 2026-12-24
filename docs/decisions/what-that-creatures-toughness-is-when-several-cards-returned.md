# What "that creature's toughness" is when several cards returned

- **Question**: Vanish into Memory exiles a mutated or melded creature and later
  returns each of its cards. "Discard cards equal to that creature's toughness"
  now has several creatures to read. How many cards?
- **Rules**: CR 731.3c, 713.8c; CR 607.3 and 701.17d, which sum the answers
  where a singular reference finds several cards, though neither covers this
  effect by its words; CR of 2026-11-06.
- **Decision**: The sum of their toughnesses. One that returns as a noncreature
  adds nothing (ruling of 2017-03-14).
- **Rejected**: No discard, since no one creature is named: the effect finds
  every card. The toughness of one creature its controller chooses: nothing
  gives that choice.
- **Site**: `data/cards/vanish-into-memory.json`, proved by the scenario
  `cr-731-3c-vanish-into-memory-discards-the-returned-cards-total-toughness`.
- **Issue**: #15665.
