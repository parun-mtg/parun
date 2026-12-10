# Whether a reversed craft activation fires Market Gnome

- **Question**: Paying for a craft ability, Market Gnome's controller exiles it
  with Food Chain, then the craft is reversed and Food Chain kept. Does "is
  exiled from the battlefield while you're activating a craft ability" still
  trigger? Likewise a cast (CR 601.2): Ashnod's Altar eats Foul Emissary, the
  emerge victim, the cast reverses and the Altar is kept. Does "when you
  sacrifice this creature while casting a spell with emerge" trigger?
- **Rules**: CR 601.2, 602.2, 603.2, 734.1; Market Gnome's ruling of 2023-11-10 that a
  mana ability activated paying for the craft triggers it, and Foul Emissary's
  that a sacrifice to Ashnod's Altar mid-cast triggers it; CR of 2026-11-06.
- **Decision**: Yes. The event is the exile, a result of the kept mana ability
  rather than of the undone action, and the craft was under way when it
  happened.
- **Rejected**: No trigger, reading the condition's craft activation as
  something CR 734.1's "no abilities trigger ... as a result of an undone
  action" reaches. The condition describes when the event happened, not what
  caused it, and the cause stands.
- **Site**: `Parun.Engine.Event.Caused.activating` and `Parun.Engine.Event.Caused.casting`,
  proved by the scenarios
  "cr-734-1-market-gnome-exiled-by-a-kept-food-chain-during-a-reversed-craft-still-triggers"
  and
  "cr-734-1-foul-emissary-eaten-by-a-kept-altar-during-a-reversed-emerge-cast-still-triggers".
- **Issue**: #8311.
