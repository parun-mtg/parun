# Reduces MTGJSON's AllPrintings.json to data/printings.json (#4118): every
# printing of a pool card, by set code and collector number, with its card's
# faces' names joined with " // " (Parun.Ingest.cardKey's key), a meld card by
# its own face (cardKey); its rarity unless common, MTGJSON's "bonus" (9
# printings) written as "special", there being no such Parun.Types.Rarity; and
# the numbers CR 718.1 says it lights. $pool is
# those keys, one per pool card file. A funny card that shares a real
# card's name (Red Herring) is left out, by its Oracle id: an un-set's basic
# land is the real card. A reversible card prints one card on both sides, and
# is that card: MTGJSON names it twice over ("X // X"). Run as
#   jq -r --slurpfile pool <(jq '[.faces[].name] | join(" // ")' data/cards/*.json) \
#     -f script/ingest/printings.jq _scratch/AllPrintings.json > data/printings.json
# One printing a line, so a new set's diff names its printings.
def sided: split(" // ") as $n | ($n | length / 2) as $half | if $n[:$half] == $n[$half:] then $n[:$half] | join(" // ") else . end;
def entry: {card} + (if .rarity == "common" then {} else {rarity} end) + (if (.lights | length) > 0 then {lights: (.lights | sort)} else {} end);
.meta.date as $date
| ($pool | map({(.): true}) | add) as $known
| [.data[] | .code as $set | .cards[] | (if .layout == "meld" then .faceName elif .layout == "reversible_card" then .name | sided else .name end) as $name | select($known[$name])
    | {set: $set, name: $name, funny: (.isFunny // false), oracle: .identifiers.scryfallOracleId, number, rarity: (if .rarity == "bonus" then "special" else .rarity end), lights: (.attractionLights // [])}]
| (reduce (.[] | select(.funny | not)) as $printing ({}; .[$printing.name][$printing.oracle] = true)) as $real
| map(select($real[.name] == null or $real[.name][.oracle]) | {set, number, card: .name, rarity, lights})
| unique
| group_by(.set)
| map("    \(.[0].set | tojson): {\n" + (map("      \(.number | tojson): \(entry | tojson)") | join(",\n")) + "\n    }")
| "{\n  \"date\": \($date | tojson),\n  \"printings\": {\n" + join(",\n") + "\n  }\n}"
