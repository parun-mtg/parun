# Whether one source's damage to one recipient adds up over the turn

- **Question**: Boros Swiftblade's double strike deals a player 1 and then 1.
  Is Impact Resonance's "greatest amount of damage dealt by a source to a
  permanent or player this turn" 2 or 1?
- **Rules**: CR 120.1, 608.2i; its ruling of 2014-11-07 says it "looks at the
  entire turn", but its example has one dealing; CR of 2026-11-06.
- **Decision**: 2. The amount a source dealt a recipient this turn is all it
  dealt them, as "if Chandra has dealt 3 or more damage this turn" adds up
  Chandra, Fire of Kaladesh's dealings. A source that changed zones is a new
  object (CR 400.7), so its dealings before and after stay apart.
- **Rejected**: The largest single damage event. The text names a source, a
  recipient and the turn, and no one time the damage was dealt.
- **Site**: `Parun.Engine.Quantity`'s `DamageDealtThisTurn` arm, proved by the
  scenario
  `impact-resonance-adds-up-a-double-strikers-two-hits-on-one-player`.
- **Issue**: #16012.
