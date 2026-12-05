#!/usr/bin/env bash
# What the orchestrator reads of a finished unit. Usage:
#   script/issue-status.sh ISSUE...
# Prints each issue's state and labels, the start of its last comment, and for
# the PR that closed it: the merge SHA, the body's `Cost:` and `Deferred`
# lines, and the changed files outside `data/`. REST only, since a cloud
# session refuses GraphQL; REST names no closer, so the closer is the merged
# PR referencing the issue whose body has a closing keyword for it.
set -euo pipefail
[ "$#" -ge 1 ] || { echo "usage: $0 ISSUE..." >&2; exit 2; }
slug=$(gh api 'repos/{owner}/{repo}' --jq .full_name)
for n in "$@"; do
  issue=$(gh api "repos/$slug/issues/$n")
  jq -r '"#\(.number) \(.state | ascii_upcase) \(.state_reason // null | if . then ascii_upcase else . end) [\([.labels[].name] | join(","))] \(.title)"' <<<"$issue"
  last=$(jq .comments <<<"$issue")
  [ "$last" -eq 0 ] ||
    gh api "repos/$slug/issues/$n/comments?per_page=1&page=$last" --jq '.[-1] | select(.) | "last comment: " + (.body | .[0:600])'
  [ "$(jq -r .state <<<"$issue")" = closed ] || continue
  closers=$(gh api "repos/$slug/issues/$n/timeline?per_page=100" | jq -r --arg slug "$slug" --arg n "$n" '
    [.[] | select(.event == "cross-referenced") | .source.issue
      | select(.pull_request.merged_at and .repository.full_name == $slug)
      | select(.body // "" | test("(?i)\\b(close[sd]?|fix(e[sd])?|resolve[sd]?):?\\s+(" + $slug + ")?#" + $n + "\\b"))
      | .number] | last // empty')
  for p in $closers; do
    gh api "repos/$slug/pulls/$p" \
      --jq '"PR #\(.number) \(.title) merge=\(.merge_commit_sha)", (.body // "" | split("\n")[] | select(test("^\\s*[-*]?\\s*\\**(Cost|Deferred)")))'
    for page in $(seq 1 30); do
      files=$(gh api "repos/$slug/pulls/$p/files?per_page=100&page=$page" --jq '.[].filename')
      [ -n "$files" ] || break
      grep -v '^data/' <<<"$files" | sed 's/^/  /' || true
    done
  done
done
