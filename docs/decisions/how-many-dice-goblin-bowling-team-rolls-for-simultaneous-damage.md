# How many dice Goblin Bowling Team rolls for simultaneous damage

- **Question**: Goblin Bowling Team "deals that much damage plus the result of
  a six-sided die roll to that permanent or player instead". When it deals
  damage to two creatures at once, does it roll once for both, or once for
  each?
- **Rules**: CR 510.2, 614.1a, 614.5, 616.1, 706.1. The card has no ruling. CR
  of 2026-11-06.
- **Decision**: Once for each permanent or player, as the replacement applies
  to the damage dealt to it.
- **Rejected**: One die shared by the batch. The text replaces damage to "a
  permanent or player" and adds a roll "to that permanent or player", and every
  other replacement effect on damage applies to each recipient's event apart.
- **Site**: `Parun.Engine.Event.Core.apply`'s `DamageRewrite.AddDieRoll` arm,
  proved by the scenario
  `goblin-bowling-team-rolls-apart-for-each-creature-it-damages`.
- **Issue**: #16909.
