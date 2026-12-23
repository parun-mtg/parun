# What follows a replaced entry is its own event

- **Question**: Land Equilibrium replaces each of two lands entering together
  with "puts that land onto the battlefield then sacrifices a land". Both
  entries are judged first (CR 614.12, 616.1); are the two sacrifices that
  follow one event or one each? Under The Gitrog Monster ("one or more land
  cards are put into your graveyard") its controller draws two cards or one.
- **Rules**: CR 603.2c, 614.6, 614.12, 616.1, 608.2c; Land Equilibrium's
  rulings of 2009-10-01, none on two lands at once; CR of 2026-11-06.
- **Decision**: One event per replaced entry, run in entry order once the
  batch has entered and its event has closed: each replacement makes its own
  modified event (CR 614.6), whose sacrifice is chosen for and performed
  after the one before it, the same on every road a batch takes.
- **Rejected**: One event for every sacrifice of the batch, as two Banisher
  Priests' returns grouped them before: the sacrifices are separate
  instructions of separate replacements, each chosen with the earlier one
  done, not one instruction's simultaneous parts
  (`each-age-counters-payment-of-a-cumulative-upkeep-is-its-own-event.md`'s
  reasoning).
- **Site**: `Parun.Engine.Resolve.Effect.runEntryEffects`, which runs them
  only once no event is open (`Event.eventOpen`), so every drain inside a
  bracket (a ForEach pass, a nested batch) leaves them for the one after the
  outermost bracket, a ForEach pass's own included
  (`Resolve.Arms.Zones.forEach`, before the body's next action);
  `runEntryEffect`, which holds no sibling off the battlefield for them; and
  the search arm, which drains before its shuffle, a pass's shuffles waiting
  for its drain (`Resolve.Common.runPendingShuffles`).
  Proved by the scenarios
  `land-equilibrium/cr-603-2c-two-banisher-priests-returns-sacrifices-are-two-gitrog-events`,
  `land-equilibrium/cr-603-2c-splendid-reclamation-s-sacrifices-are-two-gitrog-events`,
  `land-equilibrium/cr-603-2c-explosive-vegetation-s-sacrifices-are-two-gitrog-events`,
  `land-equilibrium/cr-603-2c-natural-balance-s-sacrifices-are-two-gitrog-events`,
  `land-equilibrium/cr-614-12-rise-of-the-dark-realms-s-sacrifice-sees-ashaya-s-batch-mate`,
  `land-equilibrium/cr-614-6-rampant-growth-shuffles-in-the-land-wheel-of-sun-and-moon-put-on-the-bottom`,
  `land-equilibrium/cr-614-6-natural-balance-shuffles-in-the-land-wheel-of-sun-and-moon-put-on-the-bottom`,
  `land-equilibrium/cr-614-6-chaotic-transformation-shuffles-in-the-land-wheel-of-sun-and-moon-put-on-the-bottom`,
  `land-equilibrium/cr-614-6-chaos-is-my-plaything-puts-the-rest-beneath-the-land-it-sacrificed`
  and
  `land-equilibrium/cr-614-6-chaos-mutation-puts-the-rest-beneath-the-land-it-sacrificed`.
- **Issue**: #13817, #13832, #13841.
