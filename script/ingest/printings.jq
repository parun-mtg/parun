# Reduces MTGJSON's AllPrintings.json to data/printings.json (#4118): every
# printing of a pool card, by set code and collector number, with its card's
# faces' names joined with " // " (Parun.Ingest.cardKey's key), a meld card by
# its own face (cardKey); its rarity unless common, MTGJSON's "bonus" (9
# printings) written as "special", there being no such Parun.Types.Rarity;
# the numbers CR 718.1 says it lights; its border unless black; its watermark,
# every set's symbol ("set (LEA)") being the one "set";
# its marks, a letter each (Parun.Codec.PrintingMark), read over all its faces;
# and its year where that isn't its set's. Then the sets those printings are of,
# each by its name, release date, type and whether it is digital-only. An artist
# and an illustration are in data/printing-art.json. $pool is
# those keys, one per pool card file. A funny card that shares a real
# card's name goes by its variant's key, its set's name, "playtest" or
# "Plane" in brackets, if the pool has that (Joven and Chandler); else it is left out (Red
# Herring), by its Oracle id: an un-set's basic land is the real card. Of the
# cards an un-set prints under one name (Ineffable Blessing), each goes by the
# letter of its number, or where a reprint has none by the one `reprinted`
# gives it, read off its text. A
# reversible card prints one card on both sides, and
# is that card: MTGJSON names it twice over ("X // X"). Run as
#   jq -r --slurpfile pool <(jq '([.faces[].name] | join(" // ")) + if .variant then " (\(.variant))" else "" end' data/cards/*.json) \
#     -f script/ingest/printings.jq _scratch/AllPrintings.json > data/printings.json
# MTGJSON stamps few of Unfinity's acorn cards, so a UNF card that no Vintage
# deck may hold counts as one.
# One printing a line, so a new set's diff names its printings.
def sided: split(" // ") as $n | ($n | length / 2) as $half | if $n[:$half] == $n[$half:] then $n[:$half] | join(" // ") else . end;
# Reminder text's parenthesis, apart from those of Gatherer's old hybrid symbols
# ("{(u/r)}"). No basic land is marked: the text MTGJSON gives one is Oracle's, not
# printed on it. Nor, below, is a card no face of which is a permanent's: no
# creature is one, and a crewed Vehicle is.
def permanent: .types | any(IN("Artifact", "Battle", "Creature", "Enchantment", "Land", "Planeswalker"));
def marks($set):
  (if (.flavorText // "") != "" then "f" else "" end)
  + (if (.supertypes | index("Basic") | not) and (.originalText // .text // "" | gsub("\\{[^{}]*\\}"; "") | contains("(")) then "r" else "" end)
  + (if .frameVersion == "1993" or .frameVersion == "1997" then "o" else "" end)
  + (if .promoTypes // [] | index("boosterfun") then "b" else "" end)
  + (if .promoTypes // [] | index("playtest") then "p" else "" end)
  + (if (.language // "English") != "English" then "l" else "" end)
  + (if $set == "UNF" and (.securityStamp == "acorn" or .legalities.vintage == null) then "a" else "" end);
def reprinted: {ULST: {"37": "c", "38": "a"}};
def lettered($set): .number as $number | reprinted[$set][$number] // ($number | capture("[0-9](?<letter>[a-z])$").letter);
def entry:
  {card}
  + (if .rarity == "common" then {} else {rarity} end)
  + (if (.lights | length) > 0 then {lights: (.lights | sort)} else {} end)
  + (if .border == "black" then {} else {border} end)
  + (if .watermark then {watermark} else {} end)
  + (if .marks == "" then {} else {marks} end)
  + (if .year then {year} else {} end);
.meta.date as $date
| .data as $data
| ($pool | map({(.): true}) | add) as $known
| [.data[] | .code as $set | .name as $titled | (.releaseDate[:4] | tonumber) as $year | .cards[] | (.promoTypes // [] | index("playtest")) as $playtest | (if .layout == "meld" then .faceName elif .layout == "reversible_card" then .name | sided else .name end) as $plain
    | ([(lettered($set) | " (\(.))"), " (\($titled))", (if $playtest then " (playtest)" else empty end), (if .types | index("Plane") then " (Plane)" else empty end)] | map($plain + .) | map(select($known[.])) | first // $plain) as $name | select($known[$name])
    | {set: $set, name: $name, funny: (.isFunny // false), oracle: .identifiers.scryfallOracleId, number, rarity: (if .rarity == "bonus" then "special" else .rarity end), lights: (.attractionLights // []),
       border: .borderColor, watermark: (.watermark | if . and startswith("set (") then "set" else . end), marks: marks($set), permanent: permanent, year: (.originalReleaseDate // "" | .[:4] | if . == "" or tonumber == $year then null else tonumber end)}]
| (reduce (.[] | select(.funny | not)) as $printing ({}; .[$printing.name][$printing.oracle] = true)) as $real
| map(select($real[.name] == null or $real[.name][.oracle]) | {set, number, card: .name, rarity, lights, border, watermark, marks, permanent, year})
| group_by([.set, .card, .lights, .number])
| map(. as $faces | .[0] + {watermark: ([$faces[].watermark | values] | first // null), marks: ("frobpla" | explode | map([.] | implode | select(. as $mark | any($faces[]; .marks | contains($mark)) and ($mark != "r" or any($faces[]; .permanent)))) | add // "")})
| group_by(.set)
| map({code: .[0].set, lines: map("      \(.number | tojson): \(entry | tojson)")})
| "{\n  \"date\": \($date | tojson),\n  \"printings\": {\n"
  + (map("    \(.code | tojson): {\n" + (.lines | join(",\n")) + "\n    }") | join(",\n"))
  + "\n  },\n  \"sets\": {\n"
  + (map("    \(.code | tojson): \($data[.code] | {name, released: .releaseDate, type} + (if .isOnlineOnly then {digital: true} else {} end) | tojson)") | join(",\n"))
  + "\n  }\n}"
