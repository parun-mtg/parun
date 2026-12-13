#!/usr/bin/env bash
# Wait on issues dispatched with a `claude*` label (`claude-opus` or
# `claude-sonnet`, docs/agents/label-routine.md). Usage:
#   script/wait-issues.sh ISSUE...
# Polls every four minutes and exits 0 as soon as one issue closes ("CLOSED
# N"), loses its `claude*` label ("UNLABELLED N"), or, still open and
# labelled, is cross-referenced by a PR merged after its latest `claude*`
# label ("MERGED N (PR P)": a unit whose PR said "related to" and left the
# issue open). Each way the orchestrator has something to read. A failed
# reading is skipped and retried on the next round. REST only, since a cloud
# session refuses GraphQL.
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
    merged=$(gh api --paginate "repos/$slug/issues/$n/timeline?per_page=100" 2>/dev/null | jq -s -r '
      add
      | (map(select(.event == "labeled" and (.label.name | startswith("claude")))) | last | .created_at) as $labelled
      | map(select(.event == "cross-referenced" and (.source.issue.pull_request.merged_at // "") > $labelled))
      | first | .source.issue.number // empty') || continue
    [ -z "$merged" ] || { echo "MERGED $n (PR $merged)"; exit 0; }
  done
  sleep 240
done
