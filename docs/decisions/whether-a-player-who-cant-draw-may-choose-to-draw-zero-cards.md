# Whether a player who can't draw may choose to draw zero cards

- **Question**: "You may draw a card for each experience counter you have. If
  you do, discard a card" (Katara, Waterbending Master) with no counters,
  while an effect stops the player's draws: may they still choose it?
- **Rules**: CR 121.2b, 121.3, 121.3a, 608.2d; CR of 2026-11-06.
- **Decision**: Yes, under a limit (Narset, Parter of Veils) and an outright
  "can't draw cards" (Omen Machine) alike. The rules withhold a choice to draw
  "a card" or "multiple cards", and zero cards is neither. Sanctum of Calm
  Waters' ruling of 2020-06-23 treats zero as a choice of its own: "you may
  choose to draw zero cards and discard one".
- **Rejected**: Withholding any offered draw from a player who can't draw,
  whatever its number. Nothing the option asks for is then forbidden or
  impossible, which is all CR 608.2d bars.
- **Site**: `Parun.Engine.Resolve.Common.effectIsImpossible`'s `Draw` arm.
  Proved by the scenarios
  `cr-121-2b-a-player-at-the-limit-may-still-draw-zero-cards` and
  `cr-121-3-a-player-who-can-t-draw-may-still-draw-zero-cards`.
- **Issue**: #15506.
