# Whether Lae'zel's Acrobatics returns a creature that could not return at first

- **Question**: On a 10 to 20, Worms of the Earth keeps an exiled Dryad Arbor
  from returning as the spell resolves, and is gone by the end step. Is the
  Arbor among "those cards" returned then?
- **Rules**: CR 406.7, 609.3, 614.17d; CR of 2026-11-06.
- **Decision**: Yes. "Those cards" are the cards first exiled all through that
  row, and a card already in exile can be exiled again.
- **Rejected**: Only the cards that returned and were exiled again, which leaves
  the Arbor in exile for good.
- **Site**: the second exile, over both slots, in
  `data/cards/laezels-acrobatics.json`, proved by the scenario
  `laezels-acrobatics-returns-at-the-end-step-a-creature-worms-of-the-earth-barred-at-first`.
- **Issue**: #15645.
