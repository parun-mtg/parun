# Whether Lightning Colt, an instant creature, enters

- **Question**: Lightning Colt is an instant and a creature. CR 110.4b has a
  creature spell enter the battlefield as it resolves; CR 304.4 says instants
  can't enter it.
- **Rules**: CR 101.1, 110.4b, 304.4, 400.4a, 608.3; no ruling; CR of
  2026-11-06.
- **Decision**: The spell enters as it resolves. An effect putting the card onto
  the battlefield leaves it where it is (CR 400.4a).
- **Rejected**: That the spell stays put as well. Its one ability triggers when
  it enters, so the card contradicts CR 304.4 (CR 101.1), and nothing it says
  reaches a move that isn't its own resolution.
- **Site**: `Parun.Engine.Card.isPermanent` and
  `Parun.Engine.Event.Move.cardStaysPut`. Proved by the scenarios
  `lightning-colt-cast-on-an-opponents-turn-enters-and-deals-three` and
  `lightning-colt-is-not-put-onto-the-battlefield-from-a-graveyard`.
- **Issue**: #16660.
