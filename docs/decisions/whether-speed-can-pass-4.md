# Whether speed can pass 4

- **Question**: CR 702.179e says a player has max speed "if their speed is
  4", and no rule says what a speed above 4 is. Gomif, Fast Racer's "Your
  speed can increase beyond 4" lifts CR 702.179d's "less than 4"; is a speed
  above 4 max speed?
- **Rules**: CR 702.179b, 702.179d, 702.179e, 702.179f, 702.178a; Gomif's
  reminder "You're still at max speed at 4 or greater"; the reminder "Max
  speed is 4", and Hazoret, Godseeker's ruling of 2025-02-07 'A player "has
  max speed" if their speed is 4'; CR of 2026-11-06.
- **Decision**: Yes: a player at 4 or more has max speed, as Gomif's reminder
  text says. Every max speed gate is written as `AtLeast 4`.
- **Rejected**: Reading "is 4" literally (`Exactly 4`), which switches off a
  max speed ability at 5.
- **Site**: `Parun.Engine.Speed.maxSpeed`, proved by the scenario
  `speed/cr-702-178a-past-4-the-raceway-keeps-its-max-speed-ability.json` and
  `Parun.SpeedSpec`'s "CR 702.178a past max speed the Surveyor's ability is
  still offered".
- **Issue**: #809, #5326.
