# What fully stationing a Spacecraft is

- **Question**: Pirk, Heroic Captain draws "whenever you fully station a
  Spacecraft", which is "when you unlock its highest station number". Does a
  charge counter put some other way count, and who is "you"? Can one Spacecraft
  be fully stationed twice? Does Pirk's own token, "a 2/2 with flying at 6+",
  have station?
- **Rules**: CR 122.6, 205.3d, 205.3g, 702.184a, 722.1, 722.2a, 722.2b (CR of
  2026-11-06). No rule defines "fully station" or "unlock" a station number.
- **Decision**: A Spacecraft is fully stationed as its station ability puts
  charge counters on it that take it from below the highest number of its
  copiable station symbols to at least that number. "You" are that ability's
  controller. It happens again if the counters go and station crosses the
  number again. The token is an artifact with station.
- **Rejected**: Any charge counter that crosses the number, such as
  proliferate's: nobody stationed anything. Only once for each Spacecraft:
  "whenever" with no such limit. Reading the symbols it has now, so that one
  losing its abilities has no highest number: the number is printed on it. A
  token without station: "at 6+" is a station symbol, and nothing else would
  count towards it.
- **Site**: `Parun.Engine.Station` and `Parun.Engine.Resolve.Arms.Counters`'
  `putCounters`, proved by the scenarios
  `pirk-names-a-spacecraft-and-draws-as-it-is-fully-stationed` and
  `pirk-draws-only-as-his-controllers-station-ability-unlocks-the-highest-number`.
- **Issue**: #16870.
