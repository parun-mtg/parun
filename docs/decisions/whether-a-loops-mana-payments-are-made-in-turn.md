# Whether a loop's mana payments are made in turn

- **Question**: "For each ..., unless its controller pays {N}" asks several
  players. Does each pay before the next chooses, or do all choose first? It
  shows where a mana ability changes what a later player can pay: Cursed Totem
  sacrificed to Krark-Clan Ironworks frees the next player's Llanowar Elves.
- **Rules**: CR 101.4, 608.2e, 605.3a; Whirlwind Denial's ruling of 2020-01-24,
  "then pays that amount. Then each other opponent in turn order does the
  same"; Tariff's of 2008-04-01, "Then each other player in turn order does the
  same"; CR of 2026-11-06. Fade Away, Cut the Tethers and the others have no
  ruling on when mana is paid.
- **Decision**: An offer whose every option is mana alone is paid by each player
  before the next chooses, in every such loop.
- **Rejected**: Choosing first everywhere, CR 101.4's plain reading, which
  Whirlwind Denial's ruling contradicts; and paying in turn for that card alone,
  which its wording does not set apart. An offer with any other option (a
  sacrifice, a discard, life) does follow CR 101.4, as Torment of Hailfire's and
  Killing Wave's rulings have it. Sword-Point Diplomacy goes card by card instead:
  whether-sword-point-diplomacy-settles-one-card-before-the-next.md.
- **Site**: `Parun.Engine.Resolve.Effect.payRehearsed`, proved by the scenario
  `whirlwind-denial-an-opponent-pays-before-the-next-one-chooses`.
- **Issue**: #14798.
