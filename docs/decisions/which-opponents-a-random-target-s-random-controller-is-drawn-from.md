# Which opponents a random target's random controller is drawn from

- **Question**: Power Struggle exchanges the upkeep player's permanent for a
  "random target permanent of the same type that a random opponent controls".
  One opponent controls nothing of that type. Can they be the opponent drawn,
  so that nothing is exchanged?
- **Rules**: CR 115.1, 601.2c, 603.3d; CR of 2026-11-06. Power Struggle has no
  rulings. High Troller's (2019-11-12) say that targets drawn at random are
  drawn only from among legal ones, and that one leaving another target with no
  legal choice can't be drawn.
- **Decision**: No. The opponent is drawn evenly among those who control a legal
  target, then the target evenly among theirs. Where no permanent of the
  upkeep player's can be paired with an opponent's, the ability is removed
  from the stack.
- **Rejected**: Drawing among every opponent, which removes an ability that has
  a legal target to draw. Drawing among every legal target at once, which
  makes an opponent with more permanents likelier, when the card says a random
  opponent.
- **Site**: `Parun.Engine.Target.drawTargets`, proved by the scenarios
  `power-struggle-passes-over-an-opponent-with-nothing-of-the-same-type` and
  `power-struggle-draws-the-upkeep-player-s-permanent-then-an-opponent-then-theirs`.
- **Issue**: #16883.
