# A plane's you is the planar team

- **Question**: CR 901.12c applies a plane's or phenomenon's "you" to both
  members of the planar controller's team, while the card is controlled by
  just one player. What does each "you" then read? Does Tazeem's "draw a card
  for each land you control" count one member's lands or the team's, and who
  draws? Does Academy at Tolaria West's "if you have no cards in hand" ask one
  hand or both?
- **Rules**: CR 113.8, 311.7, 603.3a, 608.2c, 810.5, 901.6, 901.12c; no
  ruling (Scryfall's for Tazeem, Academy at Tolaria West, Naya, Jund,
  Selesnya Loft Gardens, Strixhaven and Pompeii checked); CR of 2026-11-06.
- **Decision**: Forced: every planar ability exists once, controlled by the
  planar controller (CR 901.12c "controlled by just one player", 311.7,
  113.8, 901.6), so a trigger triggers once and its choices are that
  player's. Not forced: a player reference the ability writes as "you"
  names the planar team. As an object or quantity, the team's: "discard
  your hand" makes each member discard their own, "target creature you
  control" (Naya) admits either member's creature, "each land you
  control" counts the team's lands, and "your devotion" (Nyx, Hotel of
  Fears) the team's permanents. As a condition, the team's: Academy's
  "if you have no cards in hand" holds only when neither member holds a
  card, Prahv's "if you cast a spell this turn" holds for both once either
  casts one, and The Golden City of Orazca's ascend counts the team's
  permanents and blesses each member. As an actor, either member, once:
  "whenever you roll the planar die" and Selesnya Loft Gardens' "whenever
  you tap a land for mana" match either member's roll or tap, City of the
  Daleks' "whenever you attack" triggers once for the team's combined
  attack (CR 805.10b), and "you may play any number of lands", Talon
  Gates' special action and Izzet Steam Maze's chaos ("spells you cast
  this turn cost {3} less") reach each member. An
  instruction's unstated subject (CR 608.2c) is the planar controller
  alone: Tazeem has the planar controller draw a card for each land the
  team controls, Jund makes two Goblins, Strixhaven returns one card, and
  the mana Selesnya's ability adds is its controller's. "The top card of
  your library" names the planar controller's library, the team having no
  one top card, and a card the planar controller moves "from your hand" is
  one of their own (CR 810.5): Pools of Becoming bottoms the planar
  controller's hand alone and they draw that many.
- **Rejected**: Each member's own instance, each with that member's "you"
  (this entry's earlier decision, #9165): CR 901.12c and 311.7 have one
  player control the plane and its chaos ability. "You" as the team for an
  unstated subject too: Tazeem would draw both members the team's count and
  Jund would make four Goblins. Reading "you" from the data's defaulted
  player fields (#10091): a token's creator and an entering card's
  controller default to "you" where the card prints none.
- **Site**: `Parun.Engine.Plane.readsYouAsTeam`, read by
  `Parun.Engine.SourceContext.framedWith` (`Filter.youIsTeam`, which
  `Parun.Engine.Filter.relationHolds` and `Parun.Engine.Count.zoneHolder`
  read), `Parun.Engine.PlayerEffect.inScopeWithin` and
  `Parun.Engine.Plane.teamScope` (the scope a stored effect bakes); and through
  `Parun.Engine.Plane.planarYous` by `Parun.Engine.Event.Trigger`'s
  `eventTriggers` and delayed matching,
  `Parun.Engine.Resolve.Slots.objectRefObjects`' `EachCardInYourHand` (but
  `Parun.Engine.Resolve.Arms.Zones.moveToZone`'s, the controller's own),
  `Parun.Engine.Action.sorcerySpeedGrants` and
  `Parun.Engine.PlayerDesignation.gaining`; through `Count.zoneHolder` by
  `Parun.Engine.Quantity`'s `yoursOf`; and through `Filter.readRelation` by
  `Parun.Engine.Event.Binding.teamDeclaration`. Proved by the
  `data/scenarios/planechase/cr-901-12c-*`, `cr-805-10b-*` and `cr-810-5-*`
  scenarios.
- **Issue**: #9165, #9178, #10054, #10085, #10093, #10108, #10109.
