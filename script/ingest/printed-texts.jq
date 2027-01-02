# Reduces MTGJSON's AllPrintings.json to data/printed-texts.json (#15284):
# the words printed on each printing data/printings.json names, by set code
# and collector number, a number per face in the card's order, each the
# position in "texts" of what that face says, or null where MTGJSON records
# nothing. $table is data/printings.json, regenerated first
# (script/ingest/printings.jq). Run as
#   jq -r --slurpfile table data/printings.json \
#     -f script/ingest/printed-texts.jq _scratch/AllPrintings.json > data/printed-texts.json
# MTGJSON's originalText is cleaned as follows; what each rule meets is in
# its comment.

# Gatherer's old spellings of the symbols: "ocT" for {T}, "{1GG}" for
# {1}{G}{G}, "{(u/r)}" and "{(}u/r{)}" for {U/R}, "{Si}" for {S}; and a basic
# land's lone "G", its large mana symbol.
def symbols:
  if test("[{]|oc?T") | not then . else gsub("\\{\\{"; "{") | gsub("\\}\\}"; "}") | gsub("\\boc?T\\b|\\{[oc]T\\}"; "{T}")
  | gsub("\\{\\(\\}(?<a>[^{}()]*)(\\{\\)\\}|\\)\\})"; "{\(.a)}")
  # "{(}g/w){G/W}" says its symbol twice.
  | gsub("\\{\\(\\}[^{}()]*\\)(?=\\{)"; "")
  | gsub("\\{(?<a>[^{}]*)\\}";
      if .a | test("^([0-9]+|[A-Z]|TK|CHAOS|∞|1/2)$") then "{\(.a)}"
      else [.a | scan("\\([^)]*\\)|[^()/](?:/[^()/])+|[0-9]+|Si|.") | gsub("[()]"; "") | if . == "Si" then "S" else ascii_upcase end | "{\(.)}"] | add // ""
      end) end
  | if test("^[WUBRGC]$") then "{\(.)}" else . end;
# Escaped and real carriage returns and tabs, the layout marks around a
# prototype's box, a joining mark with nothing after it, and the artist's name
# some texts end with (Fire // Ice in CMD).
def trimmed: ltrimstr(" ") | rtrimstr(" ");
def tidy($artists):
  gsub("\\\\[rt]|\r|\t"; "") | split("\n") | map(trimmed | select(startswith("//PRT") | not))
  | until(length < 2 or (.[-1] as $last | $last != "" and all($artists[]; . != $last)); .[:-1])
  | join("\n") | if endswith(" //") then .[:-3] else . end | trimmed | symbols;
def tokens: [ascii_downcase | scan("[a-z0-9]+")] | unique;
def shared($a; $b): $a | map(select(. as $x | $b | bsearch($x) >= 0)) | length;
# The parts of a text that joins its card's faces' by " // " or by a line of
# "//", "--" or more dashes.
def parts: [splits("\\n\\s*(//|-{2,})\\s*(\\n|$)|\\s//\\s")] | map(select(. != ""));
# A part less the name, cost, type line and power and toughness a flip
# card's or some split cards' later part repeats before its text.
def headless($names):
  split("\n") as $lines
  | if ($lines | length) > 1 and any($names[]; . as $n | $lines[0] | startswith($n) and (.[($n | length):] | test("^\\s*(\\{[^}]*\\})*$")))
    then $lines[1:] | until(length == 0 or (.[0] | test("^(\\{[^}]*\\})+$|^[0-9*]+/[0-9*]+$|^(Legendary |Snow |World )*(Tribal |Artifact |Enchantment )*(Creature|Instant|Sorcery|Enchantment|Artifact|Land|Planeswalker)\\b[^.]*$") | not); .[1:]) | join("\n")
    else . end;
# Which part each face says. A part goes to the face whose Oracle text it
# shares most of, that face having no part closer: an adventure's come before
# its creature's, some printings' faces hold each other's, and some hold the
# front's alone. Parts sharing nothing go in order.
def matched($faces):
  . as $parts
  | [range($parts | length) as $p | range($faces | length) as $f
      | ($parts[$p] | tokens) as $a | $faces[$f].words as $b
      | {$p, $f, score: (shared($a; $b) / ([($a + $b | unique | length), 1] | max))}]
  | sort_by(-.score, .p, .f)
  | reduce .[] as $c ({p: [], f: [], of: {}};
      if (.p | index($c.p)) or (.f | index($c.f)) or ($c.score == 0 and ($parts | length) < ($faces | length)) then .
      else .p += [$c.p] | .f += [$c.f] | .of[$c.f | tostring] = $parts[$c.p] end)
  | .of as $of | [range($faces | length) | $of[tostring]];
# MTGJSON gives some printings of sets since 2018 another card's text (a
# Commander Legends: Battle for Baldur's Gate card a Ninja Turtle's). Cards
# since then say nearly what Oracle does, so one that shares under 45% of the
# shorter text's words is dropped.
def believable($date; $words):
  $date < "2018" or (tokens as $t | shared($t; $words) >= 0.45 * ([($t | length), ($words | length)] | min) and ($words | length) > 0);

.meta.date as $date
| [.data[] | .code as $set | .releaseDate as $released | $table[0].printings[$set] as $known
    | select($known)
    | .cards | map(. + {key: (if .layout == "meld" then .faceName else .name end)}) | map(select(.key as $key | $known[.number].card | . == $key or (. != null and startswith($key + " ("))))
    | group_by(.number)[] | sort_by(.side // "")
    | map({name: (.faceName // .name), words: (.text // "" | tokens)}) as $faces
    | (map(.originalText // empty) | unique) as $raw
    | select($raw != [])
    | map(.artist) as $artists
    | {$set, number: .[0].number,
       faces: ((if length == 1 then [$raw[0] | tidy($artists)]
          else [$raw[] | tidy($artists) | parts[] | headless($faces | map(.name))] | unique_by(.) as $u | matched($faces) end)
         | to_entries | map($faces[.key].words as $words | .value | if . == null or . == "" or (believable($released; $words) | not) then null else . end))}
    | select(any(.faces[]; . != null))]
| (map(.faces[] | values) | unique) as $texts
| ($texts | to_entries | map({(.value): .key}) | add) as $at
| "{\n  \"date\": \($date | tojson),\n  \"printings\": {\n"
  + (group_by(.set) | map("    \(.[0].set | tojson): {\n" + (map("      \(.number | tojson): \([.faces[] | if . == null then null else $at[.] end] | tojson)") | join(",\n")) + "\n    }") | join(",\n"))
  + "\n  },\n  \"texts\": [\n" + ($texts | map("    " + tojson) | join(",\n")) + "\n  ]\n}"
