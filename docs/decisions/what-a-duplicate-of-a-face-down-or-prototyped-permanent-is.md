# What a duplicate of a face-down or prototyped permanent is

- **Question**: Alchemy's "conjure a duplicate" names a face-down permanent, or
  one cast prototyped. Does the conjured card have the values the permanent
  shows, or those printed on its card?
- **Rules**: CR 707.2, 708.2, 708.2a, 719.3d; no rule or ruling says what a
  duplicate is; CR of 2026-11-06.
- **Decision**: The values it shows, which are its copiable values. A duplicate
  of a face-down creature is a 2/2 card with no name and no mana cost, so it
  can't be cast for one; a duplicate of a Blitz Automaton cast for {2}{R} is a
  red 3/2 card that costs {2}{R}.
- **Rejected**: The printed card, on Toralf's Disciple's ruling (2024-11-08),
  "Treat conjured cards just as you would treat regular cards". That ruling is
  about cards conjured by name, and a face-down permanent has no name to
  conjure by.
- **Site**: `Parun.Engine.Event.Mint.markDuplicate`, proved by the scenarios
  `data/scenarios/conjure/cr-708-2-a-duplicate-of-a-face-down-creature-has-no-name-and-no-mana-cost.json`
  and `cr-719-3d-a-duplicate-of-a-prototyped-blitz-automaton-is-a-red-3-2-in-hand`.
- **Issue**: #14892.
