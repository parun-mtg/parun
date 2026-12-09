#!/usr/bin/env bash
# Times a clean, optimized build of every component, as CI builds it
# (--enable-optimization, JOBS for cabal and for GHC's -j, no semaphore), in a build
# directory of its own so it never touches dist-newstyle/. With --timings each
# module also leaves a .dump-timings file there, which
# script/build-graph.py reads. Prints the wall time in seconds.
#
#   script/build-timings.sh JOBS BUILDDIR [--timings]
set -euo pipefail
cd "$(dirname "$0")/.."

jobs=${1:?JOBS}
builddir=$(realpath -m "${2:?BUILDDIR}")
timings=${3:-}

rm -rf "$builddir"
mkdir -p "$builddir"
# A project file of its own, so cabal.project.local's -j4 and -Werror stay out.
# It names the package by absolute path, since it lives in the build directory.
ghcopts="-j$jobs +RTS -A64m -RTS"
if [ "$timings" = --timings ]; then ghcopts="$ghcopts -ddump-timings -ddump-to-file"; fi
cat >"$builddir/measure.project" <<EOF
packages: $PWD
executable-dynamic: False
shared: False
optimization: True
active-repositories: :none
benchmarks: True
tests: True

program-options
  ghc-options: $ghcopts
EOF

start=$(date +%s.%N)
cabal build all -v1 --project-file="$builddir/measure.project" \
  --builddir="$builddir" --jobs="$jobs" >"$builddir/build.log" 2>&1
end=$(date +%s.%N)
echo "$end - $start" | bc
