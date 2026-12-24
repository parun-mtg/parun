# What mana value a transformed token copy has

- **Question**: Cackling Counterpart copies Thraben Gargoyle, and the token
  transforms into Stonewing Antagonizer. Is its mana value its front face's 1,
  or the 0 of a copy of a back face? And a disturbed Lunarch Veteran that
  Ertai's Meddling returns to the stack, a copy a double-faced card represents?
- **Rules**: CR 202.3a, 202.3b, 707.8a, 707.10g, 712.6d; no ruling names a
  token. CR of 2026-11-06.
- **Decision**: 1. The token is a double-faced permanent with a front face of
  its own, so the first sentence of CR 202.3b covers it. So is a token copied
  from a permanent whose back face is up, and one a copy of a double-faced
  spell becomes. A Clone of any of them copies the back face alone and has 0.
  The returned Veteran has 1 too, on the stack and on the battlefield: a copy of
  a double-faced spell has both faces (CR 707.10g), whether or not a card
  represents it.
- **Rejected**: 0, reading the token's back face as "a copy of the back face"
  (CR 202.3b, second sentence): that sentence is about an object copying one
  face, and this token copies both. Its parenthesis, "even if the card
  representing that copy is itself a double-faced card", doesn't reach the
  Veteran either: it is about a double-faced card that copies one face, such as
  Mirrorhall Mimic, whose own second face lends the copy no mana cost.
- **Site**: `Parun.Engine.Event.Copy.liveCopiedToken`, proved by the scenarios
  `isolate-exiles-a-transformed-token-copy-of-thraben-gargoyle`,
  `a-clone-of-a-transformed-token-copy-of-thraben-gargoyle-has-mana-value-0` and
  `ertais-meddling/ertais-meddling-returns-a-disturbed-lunarch-veteran-with-mana-value-1`.
- **Issue**: #15530, #15756.
