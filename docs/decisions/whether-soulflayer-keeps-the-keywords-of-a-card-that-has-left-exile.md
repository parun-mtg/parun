# Whether Soulflayer keeps the keywords of a card that has left exile

- **Question**: Soulflayer has flying "if a creature card with flying was
  exiled with this creature's delve ability". Does it lose flying when that
  card leaves exile, and is the card read as it was in the graveyard or as
  it is in exile?
- **Rules**: CR 607.2q, 608.2h, 608.2i, 702.1c, 613.1f; CR of 2026-11-06. CR
  607.2q links "cards exiled to pay the cost" without CR 607.2a's "in the
  exile zone". No ruling on the card (2014-11-24, 2020-01-24) speaks to
  either half.
- **Decision**: It keeps flying: "was exiled" looks back, as Colfenor's Urn's
  "have been exiled" does (2007-10-01 ruling). Each card is read as it is in
  exile, or as it last existed there. So a card Yixlid Jailer had stripped in
  the graveyard still gives its flying.
- **Rejected**: Reading only the cards still in exile, which is the wording
  of Urborg Scavengers' "as long as a card exiled with it has flying".
  Reading the card in the graveyard: a card "exiled with" an ability is
  the object in exile.
- **Site**: `Parun.Engine.Projection`'s `keywordHolders`, proved by the
  scenarios `soulflayer-keeps-the-flying-of-a-card-that-has-left-exile` and
  `soulflayer-has-the-flying-yixlid-jailer-kept-from-the-card-in-the-graveyard`.
- **Issue**: #15656.
