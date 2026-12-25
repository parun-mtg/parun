# Whether a permanent whose stun counter can't be removed can untap

- **Question**: Fear of Sleep Paralysis says stun counters can't be removed
  from an opponent's permanents. Is such a permanent's untap still an event
  another effect may replace (Bewitching Leechcraft's "remove a +1/+1 counter
  from it instead", Edge of Malacol's "put two +1/+1 counters on it instead"),
  or one that can't happen?
- **Rules**: CR 101.2, 122.1d, 614.6, 614.17b, 614.17c; CR of 2026-11-06.
- **Decision**: It can't happen, so nothing else replaces it, a cap such as
  Static Orb's does not count it, and an offer to untap it is an impossible
  option. Fear of Sleep Paralysis's ruling of 2024-09-20 says such a permanent
  can't pay a cost that includes untapping it, which CR 614.17b says of an
  event that can't happen; CR 614.17c then leaves the untap to no replacement.
- **Rejected**: The untap is proposed, CR 122.1d's replacement applies and
  does nothing, and the permanent's controller may choose another replacement
  in its place (CR 616.1). An untap whose replacement does nothing would still
  be a payment (CR 614.6), which the ruling denies.
- **Site**: `Parun.Engine.UntapRestriction.gathered`. Proved by the scenario
  `cr-614-17c-bewitching-leechcraft-takes-no-counter-for-an-untap-a-locked-stun-counter-stops`.
- **Issue**: #15884.
