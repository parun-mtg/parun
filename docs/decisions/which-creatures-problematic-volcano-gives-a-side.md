# Which creatures Problematic Volcano gives a side

- **Question**: "Creatures enter to the left or right of the volcano" follows
  the enters ability in one paragraph. Does it work before that ability has
  resolved, or if it never does? Who chooses the side? And does a creature that
  entered with a side in between get assigned again?
- **Rules**: No rule names a side. CR 614.1c and 614.12 make the sentence a
  replacement effect, and CR 614.12a times its choice without naming who makes
  it. The card's rulings say that a creature with no side chosen blocks and is
  blocked freely, the enters ability not resolving being one way to have none.
  CR of 2026-11-06.
- **Decision**: It is a static ability, working while the Volcano is on the
  battlefield. The entering creature's controller chooses, as each player does
  for their own creatures. The enters ability then assigns every creature on
  the battlefield, one with a side already included.
- **Rejected**: Part of the trigger's effect: with no duration printed it would
  outlast the Volcano (CR 611.2a). The Volcano's controller as the chooser: the
  sentence before it gives each player their own creatures. Skipping a creature
  with a side: "each player assigns their creatures" leaves none out.
- **Site**: `Parun.Engine.Side`, proved by the scenarios
  `a-creature-entering-takes-a-side-and-one-with-none-blocks-freely` and
  `a-creature-entering-before-the-sides-are-assigned-is-assigned-again`.
- **Issue**: #16810.
