# Reduces MTGJSON's AllPrintings.json to data/printing-art.json (#16825): who
# drew each printing, and which illustration a land's has. It covers every
# printing MTGJSON has, whatever the pool holds, so adding a card leaves it be.
# Run as
#   jq -r -f script/ingest/printing-art.jq _scratch/AllPrintings.json > data/printing-art.json
# "credits" is each credit's artists, as
# docs/decisions/which-artists-credits-name-the-same-person.md reads them, oldest
# first. "sets" has for each set the collector "numbers" credited, beside them
# their faces' "artists", each the place of a credit, and by number, for what has
# an illustration in common with some land, its faces' "illustrations", each a
# number printings share where the illustration is one. Artists or illustrations
# are one number where all the faces have the same, and left out where one has none.
def credit:
  (.artist // "") | gsub("[\"“][^\"”]*[\"”]-?"; "") | sub(", [Aa]ge .*$"; "") | sub("^[^/]*/"; "") | gsub("\\s+"; " ") | sub("^ "; "") | sub(" $"; "")
  | split(" & ");
# Each of these [when, value] by its place once the earliest of each value is
# put in order.
def places: group_by(.[1]) | map(min) | sort | map(.[1]);
def numbered: to_entries | map({(.value | tojson): .key}) | add;
def faced: if length == 0 or any(.[]; . == null) then null elif (unique | length) == 1 then .[:1] else . end;
def by($number): map(select(.[$number]) | {(.number): .[$number]}) | add // {};
[.data[] | .code as $set | .releaseDate as $date | .cards[]
  | {when: [$date, $set, .number, .side], set: $set, number, side, name, face: (.faceName // .name), land: (.types | index("Land") != null), credit: credit, illustration: .identifiers.scryfallIllustrationId}] as $all
| ($all | map(select(.credit != []) | [.when, .credit]) | places) as $credits
| ($credits | numbered) as $creditAt
| ($all | map(select(.land) | {(.name): true}) | add) as $lands
| ($all | map(select($lands[.name] and .illustration) | [.when, .illustration]) | places | numbered) as $illustrationAt
# A reversible card shows its first side.
| ($all | group_by([.set, .number])
    | map((reduce (sort_by(.side)[]) as $face ([]; if any(.[]; .face == $face.face) then . else . + [$face] end))
        | .[0] + {artists: (map($creditAt[.credit | tojson]) | faced), illustrations: (map($illustrationAt[.illustration | tojson]) | faced)})
    | group_by(.set)) as $sets
| "{\n  \"credits\": [\n"
  + ($credits | map("    " + tojson) | join(",\n"))
  + "\n  ],\n  \"sets\": {\n"
  + ($sets | map("    \(.[0].set | tojson): \({numbers: map(select(.artists) | .number), artists: map(.artists // empty)} + (by("illustrations") | if . == {} then {} else {illustrations: .} end) | tojson)") | join(",\n"))
  + "\n  }\n}"
