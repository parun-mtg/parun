#!/usr/bin/env bash
# Builds the web client into a directory ready to serve (default dist-web/):
# the page, its style sheet, manifest and icons, the service worker, the
# engine's Web Worker, the wasm module and its JavaScript FFI glue, the WASI
# shim, and the data directory the engine mounts, in chunks it fetches one at
# a time (decks, four slices of the cards, rules, and the scenarios' list, each
# shard of the scenarios, printed texts and boosters on demand). Every file but
# the page, its manifest and icons and the service worker is named by a hash of
# its contents, so a browser caches each until it changes, and the service
# worker (sw.js) keeps them for later visits. Runs in the wasm dev shell;
# serve the result from localhost (a secure context) with any static server:
#   nix develop .#wasm --command script/build-web.sh
set -euo pipefail
out=${1:-dist-web}
# shellcheck source=script/web-parts.sh
source "$(dirname "$0")/web-parts.sh"
build_wasm
node --check source/web/page.js
node --check source/web/engine.js
node --check source/web/data.js
node --check source/web/sw.js
rm -rf "$out"
mkdir -p "$out"
put_wasm
cp source/web/index.html source/web/style.css source/web/page.js source/web/engine.js source/web/data.js source/web/sw.js source/web/manifest.webmanifest source/web/icon.svg source/web/icon.png "$out/"
# The version and commit the settings menu shows.
version=$(awk '$1 == "version:" { print $2 }' parun.cabal)
commit=$(git rev-parse --short HEAD 2>/dev/null || echo unknown)
sed -i "s|@VERSION@|$version|; s|@COMMIT@|$commit|" "$out/index.html"
# The data directory the engine mounts, reproducibly packed in chunks, each
# merged into /data as it arrives (engine.js): the decks, formats and puzzles; the
# cards as four bundles (Parun.Registry.bundlePaths) of equal count, in path
# order; the rules data; the scenarios' titles and manifest, fetched only for
# their list, and the scenarios in shards, each fetched only to replay one of
# its own (script/scenario-shards.js); the printed texts, fetched only for a
# card's sheet; and what each set's boosters hold, fetched only to open some.
staging=$(mktemp -d)
trap 'rm -rf "$staging"' EXIT
bundle_cards
for k in 0 1 2 3; do
  pack "cards-$k" -C "$staging" "cards-$k.bundle"
done
minified decks formats puzzles legalities.json printings.json sticker-sheets printed-texts.json scenario-manifest.json scenarios boosters
pack decks -C "$staging/data" --exclude=README.md decks formats puzzles
pack rules -C "$staging/data" legalities.json printings.json sticker-sheets
pack printed -C "$staging/data" printed-texts.json
pack boosters -C "$staging/data" boosters
# Each scenario's description by its name (Parun.Scenario.Load.titlesPath),
# so the replay lists every scenario by its title without decoding each.
node -e '
const fs = require("fs");
const root = "data/scenarios";
const names = fs.readdirSync(root, { recursive: true }).filter((f) => f.endsWith(".json")).sort();
const titles = Object.fromEntries(names.map((f) => [f.slice(0, -5), JSON.parse(fs.readFileSync(root + "/" + f, "utf8")).description]));
fs.writeFileSync(process.argv[1], JSON.stringify(titles));
' "$staging/scenario-titles.json"
pack scenarios -C "$staging/data" scenario-manifest.json -C "$staging" scenario-titles.json
node script/scenario-shards.js "$staging"
shards=()
listed=
for k in $(seq 0 $(($(node -p 'require("./script/scenario-shards.json").count') - 1))); do
  shards+=("scenarios-$k")
  listed+="\"scenarios-$k\": \"./scenarios-$k.tar.gz\", "
  pack "scenarios-$k" -C "$staging/data" --files-from="$staging/shard-$k"
done
sed -i "s|// @SHARDS@|$listed|" "$out/engine.js"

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
# The shim's modules import each other by name, so its directory is renamed
# whole, by a hash of every file in it.
shim="browser_wasi_shim-$(cat "$out"/browser_wasi_shim/* | sha256sum | cut -c1-16)"
mv "$out/browser_wasi_shim" "$out/$shim"
sed -i "s|\"\\./browser_wasi_shim/|\"./$shim/|g" "$out/engine.js" "$out/data.js"
address data.js engine.js
address parun.wasm engine.js
for chunk in decks cards-0 cards-1 cards-2 cards-3 rules scenarios "${shards[@]}" printed boosters; do
  address "$chunk.tar.gz" engine.js
done
address ghc_wasm_jsffi.js engine.js
address engine.js page.js
address page.js index.html
address style.css index.html
ls -l "$out"
