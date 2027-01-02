#!/usr/bin/env sh

# Marks the pool's Un-cards ("unCard": true in data/cards/) by what
# un-cards.jq finds in _scratch/AllPrintings.json, and takes the mark off any
# other card. Run after adding a silver-bordered or acorn card.

set -o errexit
set -o nounset

names=$(mktemp)
trap 'rm -f "$names"' EXIT
jq --raw-output --from-file script/ingest/un-cards.jq _scratch/AllPrintings.json | jq --raw-input '{(.): true}' | jq --slurp add >"$names"

find data/cards -name '*.json' -print0 \
  | xargs -0 jq --raw-output --slurpfile un "$names" '
      (.synthetic != true and $un[0][[.faces[].name] | join(" // ")] == true) as $is
      | select($is != (.unCard == true))
      | "\($is) \(input_filename)"' \
  | while read -r is file; do
    if [ "$is" = true ]; then filter='.unCard = true'; else filter='del(.unCard)'; fi
    marked=$(jq --sort-keys "$filter" "$file")
    printf '%s\n' "$marked" >"$file"
  done
