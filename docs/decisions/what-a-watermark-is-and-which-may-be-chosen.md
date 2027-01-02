# What a watermark is, and which may be chosen

- **Question**: Stamp of Approval has its controller choose a watermark, and
  Watermarket and Secret Base ask whether a spell has one or shares one. Which
  watermarks are there, and when are two the same?
- **Rules**: CR 109.3 (CR of 2026-11-06): a watermark is no characteristic. No
  rule or ruling lists them.
- **Decision**: A watermark is the name MTGJSON gives a printing's, and any one
  some printing in `data/printings.json` has may be chosen. MTGJSON's `set
  (LEA)` and the like, a set's own symbol printed as a watermark, are all the
  one watermark `set`.
- **Rejected**: Only watermarks among the cards in the game: the card names no
  such limit, and the list would tell a player what hidden cards have. A
  watermark for each set's symbol: no player could tell that from the card's
  design, which is the same for all.
- **Site**: `Parun.Types.PrintingTable.watermarks`, and
  `script/ingest/printings.jq` for the sets' symbols. Proved by
  `Parun.RegistrySpec`'s "the watermarks a choice offers are those the table's
  printings have, each once" and the scenario
  `stamp-of-approval-takes-every-sets-symbol-as-one-watermark`.
- **Issue**: #16833.
