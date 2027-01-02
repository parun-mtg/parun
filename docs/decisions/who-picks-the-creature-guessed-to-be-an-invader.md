# Who picks the creature guessed to be an invader

- **Question**: Syx, Robot Overlord says "target opponent may guess if a creature
  you control is an invader". Who picks the creature? "Then you may reveal the
  name of an invader you control": only after a guess? And may its owner write
  one name twice?
- **Rules**: CR 608.2c, 608.2d; CR of 2026-11-06. The card has no rulings.
- **Decision**: The guessing opponent picks the creature and says yes or no; with
  no creature to pick there is no guess. The reveal is offered whether or not
  they guessed. The five names are different, and a deck with fewer than five has
  them all written.
- **Rejected**: The controller picking the creature: "may guess" gives the
  opponent the whole instruction, and a controller who knows the answer would
  always offer the losing one. A reveal only after a guess: "then" orders
  instructions (CR 608.2c), and "if they do" is what the card would say. One name
  twice: it would be one invader and not two.
- **Site**: `data/cards/syx-robot-overlord.json` and
  `Parun.Engine.Resolve.Arms.Damage`'s `noteSecretly`, proved by the scenario
  `data/scenarios/commander/syx-robot-overlord-has-an-opponent-guess-at-the-invaders-it-wrote-down.json`.
- **Issue**: #16918.
