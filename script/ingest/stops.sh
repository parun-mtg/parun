#!/usr/bin/env sh

# Ranks the wordings `parun read` stops at, from its stderr on stdin or in the
# files named. A wording runs from the ">>>" to the next punctuation, with
# numbers and mana costs merged. Prints, the commonest first: the cards it is
# all that is left unread of, the cards it stops at all, and the wording.
# WORDS cuts each to its first so many words, which finds what longer wordings
# share.
#
#   parun read --no-sharing --out DIR _scratch/candidates.json @NAMES 2> ERR
#   script/ingest/stops.sh [-w WORDS] ERR | head -50

set -eu

words=0
if [ "${1:-}" = -w ]; then
  words=$2
  shift 2
fi

awk -v words="$words" '
  # Names hold colons ("Circle of Protection: Red"), so the reason is found whole.
  { at = index($0, ": not read: ") }
  !at { next }
  {
    card = substr($0, 1, at - 1)
    clause = substr($0, index($0, ">>>") + 3)
    gsub(/[{][0-9wubrgcxsp\/]+[}]/, "{M}", clause)
    gsub(/([{]M[}])+/, "{M}", clause)
    gsub(/[0-9]+/, "N", clause)
    sub(/^ +/, "", clause)
    # A clause opening with its punctuation stops there for want of it.
    if (match(substr(clause, 2), /[.,:;]/)) clause = substr(clause, 1, RSTART)
    if (words > 0) {
      n = split(clause, each, / +/)
      clause = each[1]
      for (i = 2; i <= n && i <= words; i++) clause = clause " " each[i]
    }
    if (clause == "") clause = "(end)"
    if (!((card, clause) in seen)) {
      seen[card, clause] = 1
      cards[clause]++
      wordings[card]++
      last[card] = clause
    }
  }
  END {
    for (card in wordings) if (wordings[card] == 1) alone[last[card]]++
    for (clause in cards) printf "%d\t%d\t%s\n", alone[clause], cards[clause], clause
  }
' "$@" | LC_ALL=C sort -t "$(printf '\t')" -k1,1nr -k2,2nr -k3
