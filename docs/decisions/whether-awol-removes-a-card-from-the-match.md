# Whether AWOL removes a card from the match

- **Question**: AWOL puts Alice's Thragtusk "into the
  absolutely-removed-from-the-freaking-game-forever zone". Is it in her deck for
  the match's next game?
- **Rules**: CR 100.6a, 400.11b; CR of 2026-11-06. No rule names the zone, and
  the card has no rulings.
- **Decision**: It is. AWOL removes the card from this game alone, in which
  nothing can return it. It is in no zone, so nothing counts or finds it.
- **Rejected**: Removing it from the match, as "forever" can be read. The card
  says "from the game" twice, where Look at Me, I'm the DCI and Jester's Sombrero
  say "from the match".
- **Site**: `Parun.Engine.Removal.removeObjects`, which records nothing in
  `MatchScope.removals`; the scenario
  `awol-exiles-an-attacker-seen-leaving-and-then-leaves-it-in-no-zone`.
- **Issue**: #16884.
