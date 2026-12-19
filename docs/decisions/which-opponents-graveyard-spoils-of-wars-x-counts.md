# Which opponent's graveyard Spoils of War's X counts

- **Question**: Spoils of War: "X is the number of artifact and/or creature
  cards in an opponent's graveyard as you cast this spell." With two or more
  opponents, which graveyard is counted, and who picks it?
- **Rules**: CR 107.3c, 601.2b, 102.2; CR of 2026-11-06. The card's one ruling
  (2008-08-01) fixes X as the spell is cast and forbids choosing another value;
  it names no opponent. Bargaining Table's ruling (2004-10-04) on the same
  template ("X is the number of cards in an opponent's hand") has its
  controller choose an opponent, untargeted, before X.
- **Decision**: The caster chooses one opponent as the spell is announced,
  before X, Bargaining Table's way, and X counts that opponent's graveyard.
  The cast is offered where some opponent's count is payable.
- **Rejected**: Every opponent's graveyard summed, which reads "an opponent's"
  as "your opponents'"; and an engine-picked opponent, which makes a player's
  choice (CLAUDE.md's second invariant).
- **Site**: `Parun.Engine.Cast`'s `castSpell` (`Face.chosenPlayer`) and
  `gateXs`, proved by the scenarios
  `spoils-of-war-distributes-x-counters-for-the-chosen-opponent-s-artifact-and-creature-cards`
  and `spoils-of-war-is-cast-at-the-cheapest-opponent-s-graveyard`.
- **Issue**: #13633.
