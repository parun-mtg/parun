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
- **Site**: `Parun.Engine.Event.Core.changeZonesPutTogether` and
  `Parun.Engine.Resolve.Arms.Zones.moveToZone`, draining after their
  `simultaneously` bracket, and the search, drained by `applyEffectWith`;
  proved by the scenarios
  `land-equilibrium/cr-603-2c-two-banisher-priests-returns-sacrifices-are-two-gitrog-events`,
  `land-equilibrium/cr-603-2c-splendid-reclamation-s-sacrifices-are-two-gitrog-events`
  and `land-equilibrium/cr-603-2c-explosive-vegetation-s-sacrifices-are-two-gitrog-events`.
- **Issue**: #13817.
