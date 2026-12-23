# Whether players exiling cards until go in step

- **Question**: "Each opponent exiles cards from the top of their library
  until ..." (Tasha's Hideous Laughter). A player exiles such cards one at a
  time. Do several players' cards go in step, the first of each library
  together, or does one player finish before the next starts? Observable
  beside The War Doctor: bob exiling three cards and carol two is three
  triggers in step and five in turn.
- **Rules**: CR 608.2f, 101.4, 121.2c, 603.2c; Laelia, the Blade Reforged's
  ruling of 2024-06-07, which settles the pace within one library only; CR of
  2026-11-06. Etali, Primal Conqueror, Fevered Suspicion, Plargg and Nassari and
  Dream Harvest have no ruling on it.
- **Decision**: One player at a time, in APNAP order. A series of exiles can't
  be processed as one simultaneous action, so CR 608.2f takes each affected
  player individually, as CR 121.2c does for a series of draws.
- **Rejected**: In step: no rule pairs one player's second card with another's,
  and the walks differ in length. Every card at once: the ruling.
- **Site**: `Parun.Engine.Resolve.Arms.Zones.moveToZone`, over the order
  `Parun.Engine.Resolve.Slots.objectRefObjects` walks the libraries in; proved
  by the scenario
  `tashas-hideous-laughter-gives-the-war-doctor-a-time-counter-for-each-card-of-each-library`.
- **Issue**: #14597.
