# What turning the libraries over does

- **Question**: Welcome to Australia says "Players flip their libraries over
  and draw from the new top. (No peeking at cards below!)". What becomes of a
  library's order, what is seen of it, and what happens once the enchantment is
  gone?
- **Rules**: CR 401.2, 401.5, 611.3a; the card has no ruling; CR of 2026-11-06.
- **Decision**: It is a static ability. While it applies, each library lies the
  other way up: its order is reversed as the ability starts to apply, so every
  instruction (a draw, a mill, a search, a card put on top) uses the new top,
  and its top card, now face up, is seen by all. As it stops applying, each is
  reversed again, keeping what happened to it meanwhile. Two at once turn each
  library over twice.
- **Rejected**: Drawing from the bottom (`DrawsFrom`), since milling and
  searching would still see the old top. Turning them over once for good, since
  the sentence is no "when this enters". A leaves-the-battlefield trigger to
  turn them back, which would let a player draw in response.
- **Site**: `Parun.Engine.PlayerEffect.sampleStatics`;
  `data/scenarios/welcome-to-australia/`.
- **Issue**: #16873.
