# Whether Stumpsquall Hydra must take a counter itself

- **Question**: Stumpsquall Hydra's "distribute X +1/+1 counters among it and
  any number of commanders", resolving with the Hydra on the battlefield: must
  the Hydra get at least one, or may the commanders have them all?
- **Rules**: CR 107.1c, 601.2d, 608.2d; Stumpsquall Hydra's rulings of
  2020-11-10 (one speaks of the Hydra gone, none of it present); CR of
  2026-11-06.
- **Decision**: Forced: every counter goes somewhere while the Hydra is there,
  the card naming it whatever its controller chooses. Not forced: the
  commanders may have them all. CR 608.2d gives at least one to "each chosen
  player or object", and "it" is not chosen.
- **Rejected**: The Hydra as one of the recipients, so owed at least one:
  CR 601.2d's like floor is for targets, which the Hydra isn't, and no rule
  puts one under an object the effect names itself.
- **Site**: `Parun.Engine.Resolve.Arms.Counters.divide` and
  `data/cards/stumpsquall-hydra.json`'s `fewest`. Proved by
  `data/scenarios/stumpsquall-hydra-may-leave-every-counter-to-the-commanders.json`.
- **Issue**: #15160.
