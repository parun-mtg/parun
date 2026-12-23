# Whether an illegal target counts among targets with different controllers

- **Question**: Chaos Mutation targets creatures "controlled by different
  players": bob's Grizzly Bears and carol's Hill Giant. In response bob gains
  control of the Giant (Ray of Command) and the Bears die.
  Is the Giant still a legal target, or does it now share a controller with
  the dead Bears?
- **Rules**: CR 608.2b, 601.2c; CR of 2026-11-06.
- **Decision**: It is legal, and is exiled. A set of targets described
  together is compared over the targets still legal on their own. Lagrella, the
  Magpie and Cloud's Limit Break read the same way.
- **Rejected**: Judging the Bears by their last known controller, as Run Away
  Together's ruling (2022-06-10) does "only to check whether the other creature
  is a legal target". That spell always has exactly two targets, each judged
  against the other, and Parun follows the ruling there. Here one slot takes any
  number, a lone target included, and the nearest ruling for that shape,
  V.A.T.S.'s (2024-03-08), asks whether "the legal targets no longer all have
  equal toughness".
  `docs/decisions/a-capped-target-set-is-re-totalled-over-its-legal-targets.md`
  reads a total alike.
- **Site**: `Parun.Engine.Target.stillLegalAmong`, proved by the scenarios
  `chaos-mutation-exiles-a-target-whose-new-controller-also-held-the-departed-one`
  (the dead Bears) and
  `chaos-mutation-exiles-a-target-whose-new-controller-also-holds-the-hexproof-one`
  (hexproof ones, by Ranger's Guile);
  `run-away-together-judges-a-departed-target-by-its-last-controller` proves
  the other card.
- **Issue**: #14767.
