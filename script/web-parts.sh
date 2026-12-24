# shellcheck shell=bash
# What script/build-web.sh and script/build-manabrew.sh share, sourced by each
# with $out the directory it builds into.

# Builds the optimized wasm module, its path left in $wasm.
build_wasm() {
  local cabal=(wasm32-wasi-cabal --project-file=cabal.wasm.project --builddir=dist-wasm --flags=pedantic)
  "$(dirname "$0")/retry-package-db-race.sh" "${cabal[@]}" build -v1 --enable-optimization exe:parun-web
  wasm=$("${cabal[@]}" list-bin -v0 --enable-optimization exe:parun-web)
}

# The module, its JavaScript FFI glue and the WASI shim, into $out.
put_wasm() {
  "$(wasm32-wasi-ghc --print-libdir)/post-link.mjs" -i "$wasm" -o "$out/ghc_wasm_jsffi.js"
  wasm-opt -Oz --strip-debug "$wasm" -o "$out/parun.wasm"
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

# The cards as four bundles (Parun.Registry.bundlePaths) of equal count, in
# path order, into $staging. Whitespace outside strings is dropped: gzip's
# window is too short to squeeze the indentation out. Only that, not a parse
# and a print, so every token stays as written.
bundle_cards() {
  find data/cards -name '*.json' | LC_ALL=C sort > "$staging/cards"
  local slice k
  slice=$(( ($(wc -l < "$staging/cards") + 3) / 4 ))
  split -l "$slice" -d -a 1 "$staging/cards" "$staging/slice-"
  for k in 0 1 2 3; do
    touch "$staging/slice-$k"
    node -e '
const fs = require("fs");
const [list, bundle] = process.argv.slice(1);
const cards = fs.readFileSync(list, "utf8").split("\n").filter((card) => card !== "");
const compact = (json) => json.replace(/("(?:[^"\\]|\\.)*")|[ \t\r\n]+/g, "$1");
fs.writeFileSync(bundle, cards.map((card) => `${card.split("/").pop()}\0${compact(fs.readFileSync(card, "utf8"))}\0`).join(""));
' "$staging/slice-$k" "$staging/cards-$k.bundle"
  done
}
