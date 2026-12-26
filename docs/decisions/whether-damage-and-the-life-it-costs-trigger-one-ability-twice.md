# Whether damage and the life it costs trigger one ability twice

- **Question**: Sahir, Visitor in Darkness triggers "whenever a source you
  control deals exactly 1 damage to you and whenever a spell or ability you
  control causes you to lose exactly 1 life". Its first ability has it deal
  you 1 damage, which costs you 1 life: one trigger or two?
- **Rules**: CR 120.3a, 120.4c, 120.4d, 603.1b, 603.2, 603.2c; CR of
  2026-11-06. Sahir has no rulings. Firesong and Sunspeaker's ruling
  (2018-04-27) has a spell cause the life its damage gains, so an ability
  causes the life its damage costs, and both conditions hold.
- **Decision**: One. The loss is a result of the damage, processed within the
  one damage event, and an ability triggers once each time its trigger event
  occurs. Where the damage does not match, its loss still may: a Lightning
  Bolt you aim at yourself at 2 life under Worship deals 3 and costs 1, and
  triggers it.
- **Rejected**: Two, a trigger for each condition, which makes the "second time
  this ability has resolved this turn" every upkeep's; and reading a loss from
  damage as caused by no spell or ability, which Firesong and Sunspeaker's
  ruling speaks against and which would leave the Worship board alone.
- **Site**: `Parun.Engine.Event.Match`'s `AnyOf` arm and `damageCausing`,
  proved by the scenarios
  `cr-603-2c-sahirs-upkeep-damage-triggers-it-once-and-a-life-paid-draws` and
  `cr-120-4c-a-bolt-worship-cuts-to-1-life-grows-sahir`.
- **Issue**: #15947.
