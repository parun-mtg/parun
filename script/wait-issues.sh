#!/usr/bin/env bash
# Wait on issues dispatched with a `claude*` label (`claude-opus` or
# `claude-sonnet`, docs/agents/label-routine.md). Usage:
#   script/wait-issues.sh ISSUE...
# Polls every four minutes and exits 0 as soon as one issue closes ("CLOSED
# N") or, still open, loses its `claude*` label ("UNLABELLED N"): either way
# the orchestrator has something to read. A failed reading is skipped and
# retried on the next round. REST only, since a cloud session refuses GraphQL.
set -euo pipefail
[ "$#" -ge 1 ] || { echo "usage: $0 ISSUE..." >&2; exit 2; }
slug=$(gh api 'repos/{owner}/{repo}' --jq .full_name)
while :; do
  for n in "$@"; do
    reading=$(gh api "repos/$slug/issues/$n" --jq '.state + " " + ([.labels[].name] | join(","))' 2>/dev/null) || continue
    case "$reading" in
      closed*) echo "CLOSED $n"; exit 0 ;;
      *claude*) ;;
      *) echo "UNLABELLED $n ($reading)"; exit 0 ;;
    esac
  done
  sleep 240
done
