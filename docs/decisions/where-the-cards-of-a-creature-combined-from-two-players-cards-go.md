# Where the cards of a creature combined from two players' cards go

- **Question**: An augment card can join another player's host. Who owns the
  creature, and where does each card go when it leaves the battlefield, or when
  one of the two owners leaves the game?
- **Rules**: CR 108.3, 400.3, 731.3, 800.4a; CR of 2026-11-06. Every permanent
  the CR lets several cards represent has one owner. Augment's ruling
  (2018-01-19) says only that the host's controller controls it.
- **Decision**: It is the host's owner's, and each card goes to its own owner's
  zone, each owner arranging and shuffling their own. If the host's owner
  leaves the game, the augment card is exiled, as CR 800.4a exiles what a
  departing player controlled. If the augment card's owner leaves, the card
  goes and the creature stays as it is.
  The same holds of two creature cards combined, whose owner
  docs/decisions/what-two-creature-cards-combined-into-one-become.md names in
  the host's place.
- **Rejected**: Both cards to the host's owner, which CR 400.3 forbids. The
  augment card leaving with the host's owner, who doesn't own it. The creature
  reverting to its host, since nothing ends the combination.
- **Site**: `Parun.Types.ComponentCard`'s `owner`, read by
  `Parun.Engine.Game.ownerOfComponent`; `Parun.Engine.Departure`. Proved by
  data/scenarios/augment.
- **Issue**: #16837.
