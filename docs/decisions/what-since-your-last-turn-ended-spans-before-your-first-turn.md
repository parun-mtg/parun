# What "since your last turn ended" spans before your first turn

- **Question**: Premature Burial targets a creature "that entered since your
  last turn ended". Which creatures qualify for a player who has had no turn
  yet?
- **Rules**: CR 102.1, 400.7, 608.2i; CR of 2026-11-06. Scryfall lists no
  rulings for the card.
- **Decision**: Every creature, whenever it entered: a window whose opening
  never happened excludes nothing.
- **Rejected**: No creature, reading a missing last turn as an empty window:
  it leaves the card without a target on a board where every creature arrived
  after the player's previous turn would have ended, had there been one.
- **Site**: `Parun.Engine.Game.arrivalSinceOwnLastTurn`, proved by the
  scenario `premature-burial-takes-a-creature-that-entered-before-alice-s-first-turn`.
  `Parun.Engine.Game.turnLog`'s `SinceOwnLastTurn` reads the same way
  (Marchesa, Resolute Monarch's "since your last turn"), and
  `Parun.Engine.Game.sinceLastUpkeep` (Shape of the Wiitigo's "since your last
  upkeep", the scenario
  `shape-of-the-wiitigo-grows-after-an-attack-and-shrinks-after-an-upkeep-without-one`),
  and `Parun.Engine.Game.castsSinceLastTurnBegan` (Concert Kaboomist's "since the
  beginning of your last turn", the scenario
  `concert-kaboomist-turned-face-up-before-a-second-turn-counts-every-noncreature-spell`).
- **Issue**: #7285.
