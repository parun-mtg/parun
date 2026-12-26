# Whether excess damage adds up over the turn

- **Question**: Lightning Bolt deals an indestructible 0/1 excess damage, then
  Overclocked Electromancer deals it more in combat. Is the X of "if that
  creature was dealt excess damage this turn, you get X {E}, where X is that
  excess damage" both excesses, or the combat damage's alone?
- **Rules**: CR 120.10, 608.2i; its rulings of 2024-06-07 define excess
  damage but not its span; CR of 2026-11-06.
- **Decision**: Both, added up. "That excess damage" is what the condition
  asked about, the excess damage the creature was dealt this turn, by any
  source, as `whether-one-sources-damage-to-one-recipient-adds-up-over-the-turn`
  adds up plain damage.
- **Rejected**: The triggering damage's excess alone. The condition holds for
  a creature dealt excess damage only earlier in the turn, so the words name no
  one time it was dealt.
- **Site**: `Parun.Engine.Quantity`'s `DamageDealtThisTurn` arm, proved by the
  scenario
  `damage/cr-120-10-overclocked-electromancer-adds-the-excess-of-a-bolt-earlier-in-the-turn`.
- **Issue**: #16072.
