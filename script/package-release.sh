#!/usr/bin/env bash
# Turns a release's build artifacts (.github/workflows/build.yml), downloaded
# into ARTIFACTS one directory each, into its assets in OUT: an archive per
# platform holding the binary and the data directory it reads (`--data`, by
# default `data` in the working directory), the sdist, the Wasm build with the web client, the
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
data=$work/sdist/parun-$version/data
node "$(dirname "$0")/minify-json.js" "$out/schema.json" "$data"
mkdir "$work/stage"
for dir in "$work/parun-$version"-*/; do
  platform=$(basename "$dir")
  platform=${platform#"parun-$version-"}
  if test "$platform" = wasm; then
    asset=parun-$version-wasm
    mkdir "$work/stage/$asset"
    cp -R "$dir/artifact/web" "$dir/artifact/parun.wasm" "$work/stage/$asset/"
    tar --create --use-compress-program='gzip -9' --file "$out/$asset.tar.gz" --directory "$work/stage" "$asset"
    # npm reads a package from the archive's one directory, and installs it by
    # the asset's URL.
    mkdir "$work/npm"
    cp -R "$dir/artifact/manabrew" "$work/npm/package"
    tar --create --use-compress-program='gzip -9' --file "$out/parun-manabrew-$version.tgz" --directory "$work/npm" package
    continue
  fi
  os=${platform%-*}
  case ${platform#*-} in
    X64) arch=x86_64 ;;
    ARM64) arch=arm64 ;;
    *) echo "unknown architecture: $platform" >&2; exit 1 ;;
  esac
  asset=parun-$version-$(echo "$os" | tr "[:upper:]" "[:lower:]")-$arch
  mkdir "$work/stage/$asset"
  for binary in parun parun.exe; do
    if test -e "$dir/artifact/$binary"; then cp "$dir/artifact/$binary" "$work/stage/$asset/"; fi
  done
  cp -R "$data" "$work/stage/$asset/data"
  if test "$os" = Windows; then
    (cd "$work/stage" && zip -9 --quiet --recurse-paths "$out/$asset.zip" "$asset")
  else
    tar --create --use-compress-program='gzip -9' --file "$out/$asset.tar.gz" --directory "$work/stage" "$asset"
  fi
done
ls -l "$out"
