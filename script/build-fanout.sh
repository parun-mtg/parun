#!/usr/bin/env bash
# Measures the rebuild fan-out of an interface-changing edit to each FILE: it
# appends an exported binding, rebuilds BUILDDIR (left by
# script/build-timings.sh, whose project file it reuses) at JOBS, and
# prints the modules recompiled, the components relinked and the wall time.
# The edits accumulate, so each build recompiles only what its own edit
# reaches; every file comes back from a trap, and a last build restores the
# build directory.
#
#   script/build-fanout.sh JOBS BUILDDIR FILE...
set -euo pipefail
cd "$(dirname "$0")/.."

jobs=${1:?JOBS}
builddir=$(realpath "${2:?BUILDDIR}")
shift 2
backup=$(mktemp -d)
restore() {
  for file in "$@"; do cp "$backup/$(echo "$file" | tr / _)" "$file"; done
}
trap 'restore "$@"' EXIT

build() {
  local start end
  start=$(date +%s.%N)
  cabal build all -v1 --project-file="$builddir/measure.project" \
    --builddir="$builddir" --jobs="$jobs" --semaphore >"$builddir/fanout.log" 2>&1
  end=$(date +%s.%N)
  printf '%5d modules %3d components %6.1fs' \
    "$(grep -c ' Compiling ' "$builddir/fanout.log" || true)" \
    "$(grep -c '^Building ' "$builddir/fanout.log" || true)" \
    "$(echo "$end - $start" | bc)"
}

for file in "$@"; do
  cp "$file" "$backup/$(echo "$file" | tr / _)"
done
build >/dev/null
n=0
for file in "$@"; do
  n=$((n + 1))
  printf '\nparunBuildProbe%d :: ()\nparunBuildProbe%d = ()\n' "$n" "$n" >>"$file"
  echo "$(build)  $file"
done
restore "$@"
trap - EXIT
build >/dev/null
