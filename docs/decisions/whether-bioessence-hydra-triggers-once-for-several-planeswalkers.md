# Whether Bioessence Hydra triggers once for several planeswalkers

- **Question**: "Whenever one or more loyalty counters are put on planeswalkers
  you control, put that many +1/+1 counters on this creature." When one event
  puts loyalty counters on two planeswalkers, is that one trigger for the total
  or one for each planeswalker? Hardened Scales tells them apart.
- **Rules**: CR 603.2c, 614.1a, 701.34a; CR of 2026-11-06. The card's rulings
  (2019-05-03) speak of a single planeswalker.
- **Decision**: One trigger, for the total. The plural "planeswalkers" names
  the whole batch as the trigger event, as "one or more Humans you control" does
  on Cloaked Cadet.
- **Rejected**: One trigger for each planeswalker, which is what "on a
  creature" gives Hapatra, Vizier of Poisons (ruling of 2017-04-18); this card
  prints no such singular.
- **Site**: the trigger's `EachBatch` grouping in
  `data/cards/bioessence-hydra.json`, proved by the scenario
  `bioessence-hydra-triggers-once-when-proliferate-adds-loyalty-to-two-planeswalkers`.
- **Issue**: #14766.
