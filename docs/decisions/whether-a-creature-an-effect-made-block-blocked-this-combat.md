# Whether a creature an effect made block "blocked this combat"

- **Question**: Clockwork Beast loses a counter "if this creature attacked or
  blocked this combat". False Orders has it block though it was never declared
  as a blocker. Did it block?
- **Rules**: CR 509.3a, 509.4; CR of 2026-11-06.
- **Decision**: Yes. CR 509.3a has "blocks" trigger for a creature that becomes
  a blocker as the result of an effect, and the past tense follows it. CR 509.4
  says "never blocked" only of a creature put onto the battlefield blocking.
- **Rejected**: No, asking only the declaration, which would have "whenever this
  creature blocks" trigger for a creature that then hadn't blocked. A card about
  the declaration says so (Hollow Warrior's "not declared as").
- **Site**: `Parun.Engine.Count`'s `declaredWhere`, proved by
  `data/scenarios/attacked-look-back/clockwork-beast-loses-a-counter-for-a-block-false-orders-made.json`.
- **Issue**: #15587.
