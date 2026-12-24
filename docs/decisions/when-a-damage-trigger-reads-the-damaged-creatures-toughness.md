# When a damage trigger reads the damaged creature's toughness

- **Question**: Taii Wakeen, Perfect Shot triggers when a source you control
  deals noncombat damage to a creature equal to that creature's toughness.
  Puncture Blast deals 3 with wither, so the damage becomes three -1/-1 counters.
  Is the toughness read before or after them?
- **Rules**: CR 120.3d, 120.4b, 120.4c, 120.4d, 603.10; CR of 2026-11-06. Taii
  Wakeen's rulings of 2024-04-12 don't say.
- **Decision**: Before. Abilities that trigger when damage is dealt trigger then
  (CR 120.4b), and only afterward is the damage processed into its results (CR
  120.4c). A 3/3 dealt 3 draws a card and a 6/6 doesn't.
- **Rejected**: After, since the damage event occurs with its results (CR 120.4d)
  and triggers are normally checked against the objects just after an event (CR
  603.10). The 6/6 would draw and the 3/3 would not. CR 603.10 says "normally",
  and CR 120.4b is the rule about damage triggers.
- **Site**: `Parun.Engine.Damage.processDamage`, which stamps
  `DamageEvent.recipientToughness`, read by `Parun.Engine.Count.withDealtToughness`;
  proved by the scenarios
  `taii-wakeen-compares-wither-damage-with-the-toughness-before-its-counters` and
  `taii-wakeen-ignores-wither-damage-equal-to-the-toughness-its-counters-leave`.
- **Issue**: #15662.
