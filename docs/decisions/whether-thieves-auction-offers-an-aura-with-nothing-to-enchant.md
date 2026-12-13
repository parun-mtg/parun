# Whether Thieves' Auction offers an Aura with nothing to enchant

- **Question**: Its 2005 ruling keeps a chosen Aura with nothing to enchant in
  exile, choosable again; its 2004 ruling forbids choosing one. May a player
  choose one?
- **Rules**: CR 303.4f, 303.4g; CR of 2026-11-06.
- **Decision**: Yes, on the later and more specific ruling. Choosing one passes
  that player's pick. The auction goes on while an exiled card could enter, so
  only such Auras are left exiled, as that ruling says.
- **Rejected**: Filtering those Auras out, the 2004 ruling, which the 2005 one's
  "can still be chosen by you or another player later" contradicts.
- **Site**: `data/cards/thieves-auction.json`'s pick, a `BindObjects` made
  before the put (so CR 608.2d's filter on a put's own pick skips it), and
  repeat condition, proved by the scenarios
  `thieves-auction-keeps-an-aura-with-nothing-to-enchant-choosable` and
  `thieves-auction-goes-on-for-an-aura-that-can-enter-and-ends-on-one-that-cannot`.
- **Issue**: #6179.
