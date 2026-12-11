# Whether a library's held-back top card is its top card

- **Question**: CR 401.5 holds back a library's new top card while a spell is
  cast, an ability activated or a special action taken: it isn't revealed and
  can't be looked at. Does Vampire Nocturnus' "the top card of your library is
  black" read it meanwhile?
- **Rules**: CR 401.5, 601.2i; Vampire Nocturnus' ruling, the new top card
  "won't be revealed until you finish doing so"; adjacent, Conspicuous Snoop's
  ruling of 2020-06-23; CR of 2026-11-06.
- **Decision**: No. Until the window closes the library has no top card to any
  Scope position read, as Snoop has no ability of it.
- **Rejected**: the live top card, which would let a payment read power or
  flying off a card nobody may see, and Snoop's ruling refuses the like.
- **Site**: `Parun.Engine.Game.atPosition` through `Game.shownTop`, proved by
  `Parun.CastSpec`'s "Vampire Nocturnus reads no top card the cast itself
  exposed"; `Parun.Engine.SourceContext.framedWith`'s library-top pool
  (Skybreen) reads `Game.shownTop` too.
- **Issue**: #6408.
