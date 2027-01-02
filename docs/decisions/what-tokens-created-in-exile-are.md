# What tokens created in exile are

- **Question**: Split into Three Parts says "Create two tokens that are copies
  of it in exile, with three and four time counters on them, respectively. They
  all gain suspend." A token in exile ceases to exist at the next check of
  state-based actions, and so does a copy of a card. Do these, and what are they
  until they are cast?
- **Rules**: CR 101.1, 108.2, 111.1, 111.7, 112.2a, 702.62a, 702.62b, 704.5d,
  704.5e, 707.2, 707.12; the card has no rulings; CR of 2026-11-06.
- **Decision**: They are copies of cards, which CR 707.12 has an effect create
  in a zone and a player cast from there, owned by the player who creates them
  (CR 112.2a). The card plainly means them to be cast once their last time
  counters go, so it overrides CR 704.5e (CR 101.1) for as long as a copy has
  suspend in exile. "This card" in suspend's abilities is the copy. One nobody
  casts remains exiled, as CR 702.62a says, still with suspend. Cast, a
  permanent's copy becomes a token as it resolves; a land's copy, which suspend
  may play on its owner's upkeep (CR 305.2a), is a token on the battlefield.
  Nothing that looks for a token's creation sees them made. A target that was
  itself a token or a copy of a spell ceases to exist in exile, and its two
  copies remain.
- **Rejected**: Tokens, which CR 111.1 makes permanents and CR 111.8 would keep
  in exile even as suspend casts them. Letting the exemption end with the last
  time counter (CR 702.62b's "suspended"), which would remove the copy before
  the ability that casts it resolves. Ending it once that ability has resolved,
  which CR 702.62a's "it remains exiled" denies.
- **Site**: `Parun.Engine.Prepare.copyStands` and
  `Parun.Engine.Event.Mint.mintExiledCopy`, proved by the scenarios
  `split-into-three-parts-suspends-a-permanent-and-two-copies`,
  `split-into-three-parts-leaves-a-declined-copy-in-exile`,
  `split-into-three-parts-plays-a-copy-of-a-land` and
  `split-into-three-parts-leaves-only-the-copies-of-a-token`.
- **Issue**: #16852.
