#!/usr/bin/env bash
# Serves the web client from localhost and refreshes the page as its source
# changes, the game in progress kept (script/dev-web.js). Unlike
# script/build-web.sh it runs no wasm-opt, names no file by a hash and leaves
# the decks' facts to the browser, so check a finished change on that script's
# build. The Haskell is optimized all the same, and shares its dist-wasm/:
# unoptimized rebuilds in under half the time but plays over three times slower,
# and every reload replays the game kept.
# Runs in the wasm dev shell:
#   nix develop .#wasm --command script/dev-web.sh
# PORT picks the port (default 8080). The server runs this same script to build
# parts of the site into dist-dev-web/:
#   script/dev-web.sh PART...
# each a chunk of the data (engine.js), "cards" for all of its four, "shards"
# for every shard of the scenarios, "page" or "wasm".
set -euo pipefail
: "${BROWSER_WASI_SHIM:?is not set: run this in the wasm dev shell}" "${THREE_JS:?is not set: run this in the wasm dev shell}"
cd "$(dirname "$0")/.."
if [ $# -eq 0 ]; then
  exec node script/dev-web.js
fi
# shellcheck source=script/web-parts.sh
source script/web-parts.sh
staging=$(mktemp -d)
trap 'rm -rf "$staging"' EXIT
# A part that fails leaves the site as it was.
out=$staging/site
mkdir "$out"
shards=()
for part in "$@"; do
  case $part in
    wasm)
      build_wasm
      put_glue
      cp "$wasm" "$out/parun.wasm"
      ;;
    page)
      check_page
      put_page
      ;;
    cards | decks | rules | printed | boosters | scenarios) "put_$part" ;;
    shards) mapfile -t shards < <(shard_names) ;;
    scenarios-*) shards+=("$part") ;;
    *)
      echo "$0: no such part: $part" >&2
      exit 2
      ;;
  esac
done
if [ ${#shards[@]} -gt 0 ]; then
  put_shards "${shards[@]}"
fi
mkdir -p dist-dev-web
cp -r "$out/." dist-dev-web/
