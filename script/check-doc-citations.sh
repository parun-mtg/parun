#!/usr/bin/env sh

# Every docs/decisions/ and docs/synthetic-readings/ entry is one file, cited
# by path. Reports each cited path that does not exist, and exits 1. Reads the
# tracked tree; takes no arguments. Usage: `check-doc-citations.sh`.

set -o errexit
set -o nounset

cd "$(git rev-parse --show-toplevel)"

status=0

cited=$(git grep -ohE 'docs/(decisions|synthetic-readings)/[A-Za-z0-9._-]+\.md' -- . | sort -u)
for path in $cited; do
  if [ ! -f "$path" ]; then
    echo "cited but missing: $path"
    status=1
  fi
done

exit "$status"
