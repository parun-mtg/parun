# Whether two opponents having you draw is one instruction

- **Question**: Decoy Gambit returns each chosen creature "unless its controller
  has you draw a card". Two opponents have you draw, and one controls Alms
  Collector, which replaces an instruction to draw two or more cards. Does it
  apply?
- **Rules**: CR 118.12a, 121.2, 121.2a, 608.2f; Decoy Gambit's ruling of
  2020-04-17, "After all choices are made, you draw the appropriate number of
  cards", which doesn't say how many instructions that is; CR of 2026-11-06.
- **Decision**: It doesn't. Each opponent pays their own cost, which has you draw
  one card, so you draw for each in turn, in APNAP order, as
  `each-age-counters-payment-of-a-cumulative-upkeep-is-its-own-event.md` reads
  one player's several payments.
- **Rejected**: Summing the draws into one instruction, the ruling's wording
  taken for the event. No text instructs you to draw more than one card, and CR
  121.2a's replacements ask for one that does.
- **Site**: `Parun.Engine.Resolve.Effect.payRehearsed`, proved by the scenario
  `decoy-gambit/cr-121-2a-two-opponents-draws-are-two-instructions`.
- **Issue**: #15935.
