# Reduces MTGJSON's AtomicCards.json to what `parun ingest` reads (#9): every
# single-faced card, a scheme card (CR 314), a plane or phenomenon card (CR
# 311, CR 312), a leveler (CR 711), a Saga (CR 715), a Class (CR 717), a
# prototype card (CR 719), a Case (CR 720) and a card with mutate (CR 702.140)
# included, as a record it may build, and every vanguard card (CR 313) with its
# hand and life modifiers; every other card as a record of its faces' records
# and its layout as MTGJSON names it, which it leaves out, a meld card (CR 713)
# by its own face alone with the card it melds with and the permanent the two
# make; each with the sets it was printed in for `parun read --set`; every face's
# Oracle text by card and face name, which both stamp on the cards they write;
# and every card's legalities
# by its faces' names, as Parun.Ingest.cardKey joins them, which `parun ingest`
# writes to data/legalities.json for the pool. All three skip a funny card that
# shares a real card's name (Joven and Chandler): a bare name means the real
# card. A reversible card is a second printing of a card, so it is left out. A
# Theros challenge deck's card (Battle the Horde, Face the Hydra, Defeat a God)
# is no Magic card, so it is left out of everything. Run as
#   jq -f script/ingest/candidates.jq _scratch/AtomicCards.json > _scratch/candidates.json
def challenge: all(.printings[]; . == "TBTH" or . == "TFTH" or . == "TDAG");
# The names a digital card conjures or drafts from, which its text does not say.
def spellbook: if .relatedCards.spellbook then {spellbook: .relatedCards.spellbook} else {} end;
def real: (map(select((.isFunny // false) == false)) | select(length > 0)) // .;
def printed: {manaCost, colorIndicator, supertypes, types, subtypes, power, toughness, loyalty, defense, text};
# The front faces of each melded permanent's pair, by the permanent.
def pairs: [.data[] | real | .[0] | select(.layout == "meld" and .side == "a") | {name: .faceName, melded: (.name | split(" // ") | last)}] | group_by(.melded) | map({key: .[0].melded, value: map(.name)}) | from_entries;
# Each melded permanent's record, by its name.
def permanents: [.data[] | real | .[] | select(.layout == "meld" and .side == "b") | {key: .faceName, value: ({name: .faceName} + printed)}] | from_entries;
.data |= (map_values(map(select(challenge | not)) | select(length > 0)))
| pairs as $pairs
| permanents as $permanents
| {
  version: .meta.version,
  date: .meta.date,
  cards: [
    .data[]
    | real
    | select(all(.[]; (.isFunny // false) == false))
    | if length == 1 and (.[0].layout | IN("normal", "scheme", "planar", "leveler", "saga", "class", "case", "mutate", "prototype")) then
        .[0] | {name} + printed + spellbook + {printings}
      elif length == 1 and .[0].layout == "vanguard" then
        .[0] | {name} + printed + {hand, life, printings}
      elif length == 1 and .[0].layout == "meld" and .[0].side == "a" then
        .[0] | {name: .faceName, layout, meldsWith: (.faceName as $own | $pairs[.name | split(" // ") | last] - [$own] | first), melded: $permanents[.name | split(" // ") | last], faces: [{name: .faceName} + printed], printings}
      elif length > 1 and all(.[]; .layout | IN("transform", "modal_dfc", "split", "aftermath", "flip", "adventure", "prepare")) then
        {name: .[0].name, layout: .[0].layout, faces: [sort_by(.side)[] | {name: .faceName} + printed]} + (.[0] | spellbook + {printings})
      else
        empty
      end
  ],
  legalities: [.data[] | real | select(.[0].layout != "reversible_card") | {card: ([sort_by(.side)[] | (.faceName // .name)] | join(" // ")), legalities: .[0].legalities}],
  texts: [.data | to_entries[] | .key as $card | .value | real | .[] | {card: $card, name: (.faceName // .name), text: (.text // "")}] | unique
}
