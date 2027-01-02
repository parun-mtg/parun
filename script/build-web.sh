#!/usr/bin/env bash
# Builds the web client into a directory ready to serve (default dist-web/):
# the page, its style sheet, manifest, icons and version, the stage beside it
# (source/web/stage.html) and three.js for it, the service worker,
# the engine's Web Worker, the wasm module and its JavaScript FFI glue, the WASI
# shim, and the data directory the engine mounts, in chunks it fetches two at
# a time (decks and their facts, four bundles of the cards, rules, and the
# scenarios' list, each shard of the scenarios, printed texts and boosters on
# demand). Every file but the pages, the manifest, icons and version and the
# service worker is named by a hash of its contents, so a browser caches each
# until it changes, and the service worker (sw.js) keeps them for later visits. Runs in the wasm dev shell;
# serve the result from localhost (a secure context) with any static server:
#   nix develop .#wasm --command script/build-web.sh
set -euo pipefail
out=${1:-dist-web}
# shellcheck source=script/web-parts.sh
source "$(dirname "$0")/web-parts.sh"
build_wasm
check_page
rm -rf "$out"
mkdir -p "$out"
put_wasm
put_page
staging=$(mktemp -d)
trap 'rm -rf "$staging"' EXIT
put_cards
put_decks
put_rules
put_deck_facts
put_printed
put_boosters
put_scenarios
mapfile -t shards < <(shard_names)
put_shards "${shards[@]}"

# Content addressing, leaves first: a file's hash covers the names it refers
# to, so a change anywhere renames every file that leads to it.
hash() { sha256sum "$1" | cut -c1-16; }
# Renames name.ext to name-HASH.ext and rewrites "./name.ext" in each
# referring file.
address() {
  local file=$1
  shift
  local stem=${file%.*} ext=${file##*.}
  local named
  named="$stem-$(hash "$out/$file").$ext"
  mv "$out/$file" "$out/$named"
  for referrer in "$@"; do
    sed -i "s|\"\\./$file\"|\"./$named\"|g" "$out/$referrer"
  done
}
# A directory's modules import each other by name, so it is renamed whole, by a
# hash of every file in it.
address_directory() {
  local directory=$1
  shift
  local named
  named="$directory-$(find "$out/$directory" -type f -print0 | sort -z | xargs -0 cat | sha256sum | cut -c1-16)"
  mv "$out/$directory" "$out/$named"
  for referrer in "$@"; do
    sed -i "s|\"\\./$directory/|\"./$named/|g" "$out/$referrer"
  done
}
address_directory browser_wasi_shim engine.js data.js stage.html
address_directory three stage.html
address_directory stage stage.html
address data.js engine.js stage.html
address parun.wasm index.html stage.html
for chunk in decks cards-0 cards-1 cards-2 cards-3 rules scenarios "${shards[@]}" printed boosters; do
  address "$chunk.tar.gz" engine.js stage.html
done
address ghc_wasm_jsffi.js engine.js stage.html
address engine.js page.js
address page.js index.html
address style.css index.html
ls -l "$out"
