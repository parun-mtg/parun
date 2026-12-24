# What loyalty a copy of Ob Nixilis, the Adversary's token enters with

- **Question**: Casualty X copies Ob Nixilis with "starting loyalty X". Clever
  Impersonator then copies the token. Does it enter with that number, or with
  an X that is 0 for a permanent nobody cast with one?
- **Rules**: CR 107.3m, 306.5b, 702.153a, 707.3, 707.9b; the rulings settle
  only the token itself. CR of 2026-11-06.
- **Decision**: That number. The copy effect set the token's loyalty to the
  chosen value of X, which is then its copiable value (CR 707.9b), and a copy
  of the token takes it (CR 707.3).
- **Rejected**: 0, as for a copy of Nissa, Steward of Elements (CR 107.3m): her
  printed loyalty is X itself, where a copy effect has settled this one.
- **Site**: `Parun.Engine.Resolve.Arms.Objects`' copy of a stack object, proved
  by the scenario
  `clever-impersonator-copying-ob-nixilis-s-casualty-token-enters-with-its-loyalty`.
- **Issue**: #15649.
