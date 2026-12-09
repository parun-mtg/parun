#!/usr/bin/env sh

# Windows cannot check out a path any component of which is a device name (CON,
# PRN, AUX, NUL, COM1-COM9, LPT1-LPT9), in any case, with or without an
# extension. Usage: `check-windows-names.sh FILE...`; reports each such path
# and exits 1.

set -o errexit
set -o nounset

[ $# -eq 0 ] && exit 0

printf '%s\n' "$@" | LC_ALL=C awk '
  {
    n = split($0, parts, "/")
    for (i = 1; i <= n; i++) {
      stem = tolower(parts[i])
      sub(/\..*/, "", stem)
      if (stem ~ /^(con|prn|aux|nul|com[1-9]|lpt[1-9])$/) {
        printf "Windows device name (%s): %s\n", parts[i], $0
        status = 1
        break
      }
    }
  }
  END { exit status }
'
