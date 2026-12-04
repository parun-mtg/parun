#!/usr/bin/env sh

# `cabal sdist` packs a ustar archive, whose name field holds 100 bytes, so a
# file the package ships needs a file name of at most 100 bytes. Usage:
# `check-file-names.sh FILE...`; reports each longer name and exits 1.

set -o errexit
set -o nounset

[ $# -eq 0 ] && exit 0

# C locale, so awk's length counts bytes rather than characters.
printf '%s\n' "$@" | LC_ALL=C awk '
  {
    name = $0
    sub(/.*\//, "", name)
    if (length(name) > 100) {
      printf "file name over 100 bytes (%d): %s\n", length(name), $0
      status = 1
    }
  }
  END { exit status }
'
