# Reduces MTGJSON's AtomicCards.json to what `parun ingest` reads (#9): every
# single-faced card, a scheme card (CR 314), a plane or phenomenon card (CR 311,
# CR 312), a leveler (CR 711), a Saga (CR 715), a Class (CR 717) and a Case (CR
# 720) included, as a record it may build, and every preparation card (CR 723) as
# a record of its faces' records, which it leaves out, and every vanguard card
# (CR 313) with its hand and life modifiers; each with the sets it was printed in
# for `parun read --set`; every face's Oracle
# text by card and face name, which both stamp on the cards they write; and
# every card's legalities by its faces' names, as Parun.Ingest.cardKey joins
# them, which `parun ingest` writes to data/legalities.json for the pool. All
# three skip a funny card that shares a real card's name (Joven and Chandler):
# a bare name means the real card. A reversible card is a second printing of a
# card, so it is left out. A Theros challenge deck's card (Battle the Horde,
# Face the Hydra, Defeat a God) is no Magic card, so it is left out of
# everything. Run as
#   jq -f script/ingest/candidates.jq _scratch/AtomicCards.json > _scratch/candidates.json
def challenge: all(.printings[]; . == "TBTH" or . == "TFTH" or . == "TDAG");
def real: (map(select((.isFunny // false) == false)) | select(length > 0)) // .;
def printed: {manaCost, colorIndicator, supertypes, types, subtypes, power, toughness, loyalty, defense, text};
.data |= (map_values(map(select(challenge | not)) | select(length > 0)))
| {
  version: .meta.version,
  date: .meta.date,
  cards: [
    .data[]
    | real
    | select(all(.[]; (.isFunny // false) == false))
    | if length == 1 and (.[0].layout | IN("normal", "scheme", "planar", "leveler", "saga", "class", "case")) then
        .[0] | {name} + printed + {printings}
      elif length == 1 and .[0].layout == "vanguard" then
        .[0] | {name} + printed + {hand, life, printings}
      elif length > 1 and all(.[]; .layout == "prepare") then
        {name: .[0].name, faces: [sort_by(.side)[] | {name: .faceName} + printed], printings: .[0].printings}
      else
        empty
      end
  ],
  legalities: [.data[] | real | select(.[0].layout != "reversible_card") | {card: ([sort_by(.side)[] | (.faceName // .name)] | join(" // ")), legalities: .[0].legalities}],
  texts: [.data | to_entries[] | .key as $card | .value | real | .[] | {card: $card, name: (.faceName // .name), text: (.text // "")}] | unique
}
