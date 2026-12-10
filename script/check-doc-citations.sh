#!/usr/bin/env sh

# Every docs/decisions/ and docs/synthetic-readings/ entry is one file, cited
# by path. Reports each cited path that does not exist, and each entry its
# directory's README.md does not index exactly once, and exits 1. Reads the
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

for dir in docs/decisions docs/synthetic-readings; do
  entries=$(git ls-files "$dir" | grep -v '/README\.md$' | sed 's#.*/##' | sort)
  indexed=$(grep -oE '\]\([A-Za-z0-9._-]+\.md\)' "$dir/README.md" | sed 's/^](//; s/)$//' | sort)
  for name in $(printf '%s\n' "$entries" "$indexed" | sort | uniq -u); do
    echo "indexed or present, not both: $dir/$name"
    status=1
  done
  for name in $(printf '%s\n' "$indexed" | uniq -d); do
    echo "indexed twice: $dir/$name"
    status=1
  done
done

exit "$status"
