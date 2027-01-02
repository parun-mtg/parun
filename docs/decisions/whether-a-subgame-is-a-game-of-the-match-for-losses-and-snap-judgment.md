# Whether a subgame is a game of the match for losses and Snap Judgment

- **Question**: Bob loses a Shahrazad subgame. Has he "lost a game this match"
  for Ruff, Underdog Champ? If Snap Judgment resolves in a subgame, does the
  subgame's winner win the match?
- **Rules**: CR 100.6a, 728.1, 730.1a, 730.1b; CR of 2026-11-06.
  CR 730.1a calls a subgame "a completely separate Magic game", and no rule
  says whether a match counts it. Ruff's ruling speaks of drawn games alone.
- **Decision**: It is one for both. A finished subgame its player lost counts at
  once, in the main game and in the match's later ones. "This game" is the game
  the spell resolved in, so a subgame's winner wins the match, whatever becomes
  of the main game, which is still played out. The first such winner stands. A
  restarted game had neither winner nor loser (CR 728.1), and a Snap Judgment
  that resolved in it decides nothing.
- **Rejected**: Counting only the games a match's score counts. Shahrazad and
  Sindbad asks for "any subgames this match", so a subgame is in the match, and
  each card says "game", not "game won toward the match". Reading Snap Judgment
  in a subgame as doing nothing by CR 730.1b: what it defines has its meaning in
  the match, not in the main game.
- **Site**: `Parun.Engine.Setup.funnelBack`'s `MatchScope.losses` and
  `MatchScope.wonBy`, and `startGameFromCards`, which clears
  `MatchScope.decides`; the scenario
  `ruff-underdog-champ-counts-a-subgame-its-controller-lost` and
  `Parun.MatchScopeSpec`'s Snap Judgment cases.
- **Issue**: #16912.
