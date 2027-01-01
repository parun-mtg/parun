# shellcheck shell=bash
# What script/build-web.sh, script/build-manabrew.sh and script/dev-web.sh
# share, sourced by each with $out the directory it builds into and, to pack
# data, $staging a scratch one.

# Builds the optimized wasm module, its path left in $wasm.
build_wasm() {
  local cabal=(wasm32-wasi-cabal --project-file=cabal.wasm.project --builddir=dist-wasm --flags=pedantic)
  "$(dirname "$0")/retry-package-db-race.sh" "${cabal[@]}" build -v1 --enable-optimization exe:parun-web
  wasm=$("${cabal[@]}" list-bin -v0 --enable-optimization exe:parun-web)
}

# The module, its JavaScript FFI glue and the WASI shim, into $out.
# Optimizing it takes minutes, so the result stays beside the module for the
# next script to copy, until a build replaces the module.
put_wasm() {
  put_glue
  if ! test "$wasm.opt" -nt "$wasm"; then
    wasm-opt -Oz --strip-debug "$wasm" -o "$wasm.opt.part"
    mv "$wasm.opt.part" "$wasm.opt"
  fi
  cp "$wasm.opt" "$out/parun.wasm"
}

# What the module needs beside it, into $out.
put_glue() {
  "$(wasm32-wasi-ghc --print-libdir)/post-link.mjs" -i "$wasm" -o "$out/ghc_wasm_jsffi.js"
  cp -r "$BROWSER_WASI_SHIM/dist" "$out/browser_wasi_shim"
  # The Nix store's directories are read-only, and cp -r keeps their modes.
  chmod -R u+w "$out/browser_wasi_shim"
  cp "$BROWSER_WASI_SHIM/LICENSE-MIT" "$out/browser_wasi_shim/"
}

# An archive in $out, reproducibly packed: its name, then tar's arguments.
pack() {
  local name=$1
  shift
  tar --format=ustar --sort=name --owner=0 --group=0 --numeric-owner --mtime=@0 -cf - "$@" | gzip -9n > "$out/$name.tar.gz"
}

# Refuses the page's scripts if one does not parse.
check_page() {
  local file
  for file in page engine data sw; do
    node --check "source/web/$file.js"
  done
}

# The page's own files into $out, with the version and commit the
# settings menu shows and the scenarios' shards listed, and that version alone
# in version.txt, which an open page reads to hear of a newer build.
put_page() {
  local version commit shard listed=
  cp source/web/index.html source/web/style.css source/web/page.js source/web/engine.js source/web/data.js source/web/sw.js source/web/manifest.webmanifest source/web/icon.svg source/web/icon.png "$out/"
  version=$(awk '$1 == "version:" { print $2 }' parun.cabal)
  echo "$version" > "$out/version.txt"
  commit=$(git rev-parse --short HEAD 2>/dev/null || echo unknown)
  sed -i "s|@VERSION@|$version|; s|@COMMIT@|$commit|" "$out/index.html"
  for shard in $(shard_names); do
    listed+="\"$shard\": \"./$shard.tar.gz\", "
  done
  sed -i "s|// @SHARDS@|$listed|" "$out/engine.js"
}

# The names of the scenarios' shards.
shard_names() {
  local count
  count=$(node -p 'require("./script/scenario-shards.json").count')
  seq -f 'scenarios-%.0f' 0 $((count - 1))
}

# The data directory the engine mounts, reproducibly packed in chunks, each
# merged into /data as it arrives (engine.js), a function for each: first the
# cards as four bundles.
put_cards() {
  local k
  bundle_cards
  for k in 0 1 2 3; do
    pack "cards-$k" -C "$staging" "cards-$k.bundle"
  done
}

# The decks, formats and puzzles.
put_decks() {
  minified decks formats puzzles
  pack decks -C "$staging/data" --exclude=README.md decks formats puzzles
}

# The rules data.
put_rules() {
  minified legalities.json printings.json sticker-sheets
  pack rules -C "$staging/data" legalities.json printings.json sticker-sheets
}

# The printed texts, fetched only for a card's sheet.
put_printed() {
  minified printed-texts.json
  pack printed -C "$staging/data" printed-texts.json
}

# What each set's boosters hold, fetched only to open some.
put_boosters() {
  minified boosters
  pack boosters -C "$staging/data" boosters
}

# The scenarios' manifest and titles, fetched only for their list: each one's
# description by its name (Parun.Scenario.Load.titlesPath), so the replay
# lists every scenario by its title without decoding each.
put_scenarios() {
  minified scenario-manifest.json
  node -e '
const fs = require("fs");
const root = "data/scenarios";
const names = fs.readdirSync(root, { recursive: true }).filter((f) => f.endsWith(".json")).sort();
const titles = Object.fromEntries(names.map((f) => [f.slice(0, -5), JSON.parse(fs.readFileSync(root + "/" + f, "utf8")).description]));
fs.writeFileSync(process.argv[1], JSON.stringify(titles));
' "$staging/scenario-titles.json"
  pack scenarios -C "$staging/data" scenario-manifest.json -C "$staging" scenario-titles.json
}

# The scenarios in the shards named, each fetched only to replay one of its
# own (script/scenario-shards.js).
put_shards() {
  local shard
  node script/scenario-shards.js "$staging"
  for shard in "$@"; do
    cat "$staging/shard-${shard#scenarios-}"
  done > "$staging/sharded"
  minified --files-from="$staging/sharded"
  for shard in "$@"; do
    pack "$shard" -C "$staging/data" --files-from="$staging/shard-${shard#scenarios-}"
  done
}

# Copies of files under data/, minified, into $staging/data, named from data/,
# in place of any there.
minified() {
  rm -rf "${staging:?}/data"
  mkdir -p "$staging/data"
  tar -C data -cf - "$@" | tar -C "$staging/data" -xf -
  node script/minify-json.js "$staging/data"
}

# The cards as four bundles (Parun.Registry.bundlePaths) of equal count, in
# path order, into $staging, minified (script/minify-json.js).
bundle_cards() {
  find data/cards -name '*.json' | LC_ALL=C sort > "$staging/cards"
  local slice k
  slice=$(( ($(wc -l < "$staging/cards") + 3) / 4 ))
  split -l "$slice" -d -a 1 "$staging/cards" "$staging/slice-"
  for k in 0 1 2 3; do
    touch "$staging/slice-$k"
    node -e '
const fs = require("fs");
const { minify } = require("./script/minify-json.js");
const [list, bundle] = process.argv.slice(1);
const cards = fs.readFileSync(list, "utf8").split("\n").filter((card) => card !== "");
fs.writeFileSync(bundle, cards.map((card) => `${card.split("/").pop()}\0${minify(fs.readFileSync(card, "utf8"))}\0`).join(""));
' "$staging/slice-$k" "$staging/cards-$k.bundle"
  done
}
