# What a watermark is, and which may be chosen

- **Question**: Stamp of Approval has its controller choose a watermark, and
  Watermarket and Secret Base ask whether a spell has one or shares one. Which
  watermarks are there, when are two the same, and how many does a permanent
  with several text boxes have?
- **Rules**: CR 109.3, 207.3 (CR of 2026-11-06): a watermark is an icon in the
  text box and no characteristic. No rule or ruling lists them. Phoebe, Head of
  S.N.E.A.K.'s rulings (2018-01-19) have a stolen text box take its watermark
  along, and read all her text boxes "as if they were one".
- **Decision**: A watermark is the name MTGJSON gives a printing's, and any one
  some printing in `data/printings.json` has may be chosen. MTGJSON's `set
  (LEA)` and the like, a set's own symbol printed as a watermark, are all the
  one watermark `set`. Joined text boxes have each of their watermarks once, so
  Knight of the Widget counts a Phoebe who stole two of the Order of the
  Widget's as one.
- **Rejected**: Only watermarks among the cards in the game: the card names no
  such limit, and the list would tell a player what hidden cards have. A
  watermark for each set's symbol: no player could tell that from the card's
  design, which is the same for all. Two watermarks for that Phoebe: her text
  boxes are as one, and one has a watermark or hasn't.
- **Site**: `Parun.Types.PrintingTable.choosable`, and
  `script/ingest/printings.jq` for the sets' symbols. Proved by
  `Parun.RegistrySpec`'s "the watermarks a choice offers are those the table's
  printings have, each once, and the sets and artists are all it knows, by name" and the scenario
  `stamp-of-approval-takes-every-sets-symbol-as-one-watermark`.
- **Issue**: #16833.
