# Whether Teyo's second choice of direction moves the first effect

- **Question**: Teyo, Geometric Tactician's last ability has players attack
  only toward "the last chosen direction" until your next turn. When the same
  Teyo's ability resolves again meanwhile (The Chain Veil) and the other
  direction is chosen, does the first effect follow the new choice?
- **Rules**: CR 608.2h, 607.2d, 611.2d; CR of 2026-11-06. Teyo's rulings of
  2023-07-28 speak only of "another similar effect" that disagrees.
- **Decision**: No. Each resolution's effect keeps the direction chosen in it,
  so two that disagree both apply, and among three or more players nobody can
  attack.
- **Rejected**: Both effects read Teyo's latest choice, giving "last" work to
  do. CR 608.2h determines once what a resolving effect asks of the game, and
  CR 611.2d a continuous effect's variables; CR 607.2d's "the last chosen
  [value]" is one ability referring to another's choice, as Mystic Barrier's
  static ability does and Teyo's one ability does not.
- **Site**: `data/cards/teyo-geometric-tactician.json`, whose clauses each
  install a fixed side. The scenario
  `teyo-activated-twice-in-a-turn-keeps-both-directions`.
- **Issue**: #15199.
