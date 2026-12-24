# Whether a duplicate keeps the original's perpetual changes

- **Question**: Alchemy's "conjure a duplicate" names an object that has
  perpetually gained an ability, or whose intensity has risen. Does the
  duplicate have the change too?
- **Rules**: CR 707.2; no rule or ruling says what a duplicate is; CR of
  2026-11-06.
- **Decision**: No. A duplicate takes the original's copiable values, and CR
  707.2 leaves every other effect out of those. Gyox, Brutal Carnivora agrees:
  it gives its duplicates their perpetual +X/+X in a sentence of its own.
- **Rejected**: Carrying the changes over, on the ground that Arena treats a
  perpetual change as part of the card. No rule makes it a copiable value.
- **Site**: `Parun.Engine.Event.Mint.markDuplicate`, proved by the scenarios
  `data/scenarios/conjure/a-duplicate-of-a-creature-with-perpetual-lifelink-has-no-lifelink.json`
  and `a-duplicate-of-an-intensified-static-discharge-has-its-starting-intensity`.
- **Issue**: #14892.
