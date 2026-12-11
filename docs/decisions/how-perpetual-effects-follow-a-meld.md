# How perpetual effects follow a meld

- **Question**: Alchemy's "perpetually" follows an object across zone
  changes. When two cards meld into one permanent, or a melded permanent
  leaves, which object or objects does the effect follow?
- **Rules**: CR 713.8c, 400.7, 611.2c, 701.42a, 713.8a, 713.8e; no rule
  names perpetually; CR of 2026-11-06.
- **Decision**: It follows every component in both directions. Each half's
  effect moves onto the melded permanent, and the melded permanent's effect
  moves onto both cards as it leaves. Following an object counts as finding
  what it became under CR 713.8c. Only continuous effects are re-anchored,
  not replacement rows.
- **Rejected**: Ending the effect at the meld, CR 400.7's default, which
  would override the perpetual reading at this one zone change and no other.
  Following only the leading card, as `carryOver` does, because a spell melds
  into nothing. A game-long object id: a second identity model.
- **Site**: `Parun.Engine.Event.Carry.perpetuate` and its call in `meld`, proved by
  the scenarios `data/scenarios/meld/cr-713-8c-a-perpetual-grant-on-a-melded-permanent-follows-both-cards-it-becomes*.json`
  and `data/scenarios/meld/a-perpetual-grant-naming-a-meld-component-follows-onto-the-permanent-the-pair-melds-into*.json`.
- **Issue**: #2657.
