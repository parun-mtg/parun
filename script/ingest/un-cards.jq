# The pool's Un-cards (Parun.Types.Card.unCard), out of MTGJSON's
# AllPrintings.json: one name a line, faces joined with " // ", of each card
# whose every paper printing is silver-bordered or acorn-stamped. A basic land
# is none, nor is a card also printed in black border. An oversized souvenir
# (MTGJSON's memorabilia) is no printing of it. MTGJSON leaves the acorn off
# Unfinity's Attractions, which their legality tells (printings.jq's marks).
# docs/decisions/which-cards-are-un-cards.md. script/ingest/un-cards.sh runs it.
[.data[] | select(.type != "memorabilia") | .code as $set | .cards[] | select((.availability | index("paper")) and (.supertypes | index("Basic") | not))
  | {name, un: (.borderColor == "silver" or .securityStamp == "acorn" or ($set == "UNF" and .legalities.vintage == null))}]
| group_by(.name)[]
| select(all(.un))
| .[0].name
