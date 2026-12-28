# Reduces MTGJSON's AllPrintings.json to data/boosters/CODE.json (#15453):
# what a play booster of each set holds, or else a draft booster, for every
# set whose booster names only printings data/printings.json has. $table is
# that file, regenerated first (script/ingest/printings.jq). Run as
#   rm -f data/boosters/*.json && jq -r --slurpfile table data/printings.json \
#     -f script/ingest/boosters.jq _scratch/AllPrintings.json \
#     | awk '/^=/ { close(file); file = "data/boosters/" substr($0, 2); next } { print > file }'
# A file holds the set's name and release date; each layout, a number of
# cards from each sheet, by its weight; each sheet's printings by their
# weights, by set code and collector number, and whether its colours are
# balanced; and each printing's rarity. Foil sheets are not told apart. A
# "fixed" sheet is drawn whole, as its layouts already say (FRA's pairs).
# Named as data/decks/sets is (Parun.Decks.setCode).

# Left out: Commander Draft (CR 903.13) and sets with cards that act during
# the draft (CR 905.2).
def unlike: ["CMR", "CLB", "CMM", "CNS", "CN2"];
def file: ascii_downcase | if test("^(con|prn|aux|nul|com[0-9]|lpt[0-9])$") then . + "_" else . end | . + ".json";
# An object, a line to each of its members.
def lines($indent): if length == 0 then "{}" else "{\n" + (to_entries | map("\($indent)  \(.key | tojson): \(.value | tojson)") | join(",\n")) + "\n\($indent)}" end;
# Pairs of a printing and what is said of it, by set code and then number.
def printed: group_by(.at[0]) | map({key: .[0].at[0], value: (sort_by(.at[1]) | map({key: .at[1], value}) | from_entries)}) | from_entries;
$table[0].printings as $known
| (reduce .data[].cards[] as $card ({}; .[$card.uuid] = {at: [$card.setCode, $card.number], rarity: $card.rarity})) as $by
| .data[]
| .code as $code
| (.booster // {} | .play // .draft) as $booster
| select($booster and (unlike | index($code) | not))
| ($booster.sheets | map_values(.cards | to_entries | map($by[.key] + {value}))) as $cards
| [$cards[][]] as $every
| select(all($every[]; . as $c | $c.at and $known[$c.at[0]][$c.at[1]]))
| "=\($code | file)",
  "{",
  "  \"name\": \(.name | tojson),",
  "  \"releaseDate\": \(.releaseDate | tojson),",
  "  \"layouts\": [\n" + ($booster.boosters | map("    \({weight, contents} | tojson)") | join(",\n")) + "\n  ],",
  "  \"sheets\": {\n" + ($booster.sheets | to_entries | map("    \(.key | tojson): {\"balanced\": \(.value.balanceColors // false), \"cards\": " + ($cards[.key] | printed | lines("    ")) + "}") | join(",\n")) + "\n  },",
  "  \"rarities\": " + ($every | map({at, value: .rarity}) | unique | printed | lines("  ")),
  "}"
