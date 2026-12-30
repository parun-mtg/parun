# Who on a winning team takes the ante

- **Question**: CR 407.2 gives the ante to "the winner", but a team win (CR
  104.2c) makes several winners, and CR 805.2's primary player exists only
  under the shared team turns option. Team-Up! (CR 104.2b) makes several players
  win with no team at all.
- **Rules**: CR 407.2, 104.2b, 104.2c, 805.2; CR of 2026-11-06.
- **Decision**: The team chooses card by card, and its first seat still
  playing speaks for it. Not asked for a team of one. Several players winning
  at once choose the same way, the first of them in turn order speaking.
- **Rejected**: One winner taking all: CR 407.2's "the winner" has several (CR
  104.2c). The card's owner keeping it.
- **Site**: `Parun.Engine.Ante.payOut`, proved by the scenario
  `ante-the-winning-teams-primary-player-shares-out-the-ante`, and for players
  on no team `ante-two-players-winning-at-once-share-out-the-ante`.
- **Issue**: none.
