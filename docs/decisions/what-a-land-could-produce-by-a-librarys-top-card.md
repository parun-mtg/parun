# What a land could produce by a library's top card

- **Question**: Omnath, Locus of All looks at the top card of its controller's
  library, and adds mana of its colors if it is revealed, which three or more
  colored mana symbols in its cost allow. Made a land by Ashaya, Soul of the
  Wild, what could it produce?
- **Rules**: CR 106.7, 401.2, 608.2c; CR of 2026-11-06. CR 106.7 asks what the
  ability "would produce" if it resolved now. It does not say what a player who
  may not see the card is told.
- **Decision**: Any card could be on top, so Omnath could produce every color
  while the library holds a card, and nothing while it holds none.
- **Rejected**: Reading the real card. It is nearer the letter of CR 106.7, but
  the colors Reflecting Pool offers would then tell everyone what is on top.
  Reading it only where an effect has it revealed: the answer would turn on what
  each player may see, and
  `what-a-land-could-produce-by-its-own-resolutions-choices.md` reads a hand by
  its size alone.
- **Site**: `Parun.Engine.Foresight.instruction` and `readsUnseen`, proved by the
  scenarios
  `reflecting-pool-taps-for-blue-beside-omnath-locus-of-all-made-a-land-over-any-library`
  and
  `reflecting-pool-taps-for-green-alone-beside-a-land-omnath-locus-of-all-over-an-empty-library`.
- **Issue**: #15352.
