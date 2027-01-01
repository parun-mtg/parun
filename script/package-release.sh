#!/usr/bin/env bash
# Turns a release's build artifacts (.github/workflows/build.yml), downloaded
# into ARTIFACTS one directory each, into its assets in OUT: an archive per
# platform holding the binary and the data directory it reads (`--data`, by
# default `data` in the working directory), the sdist, the web client, the
# Manabrew engine as an npm package, and the schemas. All JSON but the sdist's,
# which is the source as written, is minified. GitHub publishes each asset's digest, so no checksum file.
#   script/package-release.sh VERSION ARTIFACTS OUT
set -euo pipefail
version=$1
artifacts=$2
out=$3
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$out"
out=$(cd "$out" && pwd)
for dir in "$artifacts/parun-$version"-*/; do
  name=$(basename "$dir")
  mkdir "$work/$name"
  tar --extract --file "$dir/artifact.tar" --directory "$work/$name"
done
# The static Linux job builds the platform-independent assets.
linux=$work/parun-$version-Linux-X64/artifact
cp "$linux/parun-$version.tar.gz" "$linux/schema.json" "$out/"
mkdir "$work/sdist"
tar --extract --gzip --file "$linux/parun-$version.tar.gz" --directory "$work/sdist"
sdist=$work/sdist/parun-$version
node "$(dirname "$0")/minify-json.js" "$out/schema.json" "$sdist/data"
# An archive in OUT of tar's remaining arguments, its members' names rewritten
# by a sed expression. That puts them under the archive's one directory without
# a copy laid out so: copying the data's tens of thousands of files for each
# platform, and deleting the copies, was most of this script's time.
pack() {
  local file=$1 rename=$2
  shift 2
  tar --create --use-compress-program='gzip -9' --file "$out/$file" --transform "$rename" "$@"
}
packing=()
for dir in "$work/parun-$version"-*/; do
  platform=$(basename "$dir")
  platform=${platform#"parun-$version-"}
  if test "$platform" = wasm; then
    pack "parun-$version-wasm.tar.gz" "s,^,parun-$version-wasm/," --directory "$dir/artifact" web &
    packing+=($!)
    # npm reads a package from the archive's one directory, and installs it by
    # the asset's URL.
    pack "parun-manabrew-$version.tgz" 's,^manabrew,package,' --directory "$dir/artifact" manabrew &
    packing+=($!)
    continue
  fi
  os=${platform%-*}
  case ${platform#*-} in
    X64) arch=x86_64 ;;
    ARM64) arch=arm64 ;;
    *) echo "unknown architecture: $platform" >&2; exit 1 ;;
  esac
  asset=parun-$version-$(echo "$os" | tr "[:upper:]" "[:lower:]")-$arch
  binary=parun
  if test "$os" = Windows; then binary=parun.exe; fi
  # Windows too: a zip compresses each of the data's files alone, which
  # triples the data's size.
  pack "$asset.tar.gz" "s,^,$asset/," --directory "$dir/artifact" "$binary" --directory "$sdist" data &
  packing+=($!)
done
# One at a time: waiting on several reports only the last one's failure.
for pid in "${packing[@]}"; do wait "$pid"; done
ls -l "$out"
