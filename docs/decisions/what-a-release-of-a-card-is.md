# What a release of a card is

- **Question**: Lona, Tracker of the Known asks whether a card was printed in
  "at least five different English language Magic releases". Which products are
  different releases, and do digital ones count?
- **Rules**: CR 109.3, 206.1 (CR of 2026-11-06). No rule defines a release, and
  Lona has no ruling.
- **Decision**: Each set code of MTGJSON in which the card has an English
  printing, promos among them, but for the sets sold only online. Several
  printings in one set are one release.
- **Rejected**: Sets sold only online, which print nothing. Foreign printings,
  which the card rules out. Only expansions and the like: a promo or a box set is
  a release too, and the card names no kind.
- **Site**: `Parun.Types.PrintingTable.releasesAmong`. Proved by
  `Parun.PrintingSpec`'s "a card's releases are the sets with an English printing
  of it, those sold only online left out" and the scenarios named
  `lona-gets-1-1-*` and `lona-takes-one-mana-*`.
- **Issue**: #16878.
