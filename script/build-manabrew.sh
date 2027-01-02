#!/usr/bin/env bash
# Builds Parun as a Manabrew engine into a directory laid out as an npm package
# (default dist-manabrew/): the module (source/web/manabrew.js) and its types,
# the wasm module, its glue and the WASI shim, and the cards, formats and
# rules data in one archive. script/package-release.sh makes a release's
# asset of it. Runs in the wasm dev shell:
#   nix develop .#wasm --command script/build-manabrew.sh
set -euo pipefail
out=${1:-dist-manabrew}
# shellcheck source=script/web-parts.sh
source "$(dirname "$0")/web-parts.sh"
build_wasm
node --check source/web/manabrew.js
node --check source/web/data.js
rm -rf "$out"
mkdir -p "$out"
put_wasm
cp source/web/manabrew.js source/web/manabrew.d.ts source/web/data.js LICENSE.txt "$out/"
staging=$(mktemp -d)
trap 'rm -rf "$staging"' EXIT
node script/bundle-data.js cards "$staging"
node script/bundle-data.js rules "$staging"
minified formats sticker-sheets
pack data -C "$staging" cards-0.bundle cards-1.bundle cards-2.bundle cards-3.bundle printings.bundle first-printings.bundle sets.bundle credits.bundle printing-art.bundle legalities.bundle -C "$staging/data" formats sticker-sheets
# Not named .gz: a server that sends such a file as gzip-encoded, as Vite's
# does, has the browser unpack it before manabrew.js can.
mv "$out/data.tar.gz" "$out/data.bin"
version=$(awk '$1 == "version:" { print $2 }' parun.cabal)
# npm wants three numbers, each without a leading zero: a second release in a
# day (0.2026.11.22.1) is written 2026.11.22-1.
IFS=. read -r _ year month day again <<< "$version"
cat > "$out/package.json" <<EOF
{
  "name": "parun-manabrew",
  "version": "$year.$((10#$month)).$((10#$day))${again:+-$again}",
  "description": "Parun, a rules engine for Magic: The Gathering, speaking the Manabrew protocol",
  "license": "0BSD",
  "type": "module",
  "main": "./manabrew.js",
  "types": "./manabrew.d.ts"
}
EOF
ls -l "$out"
