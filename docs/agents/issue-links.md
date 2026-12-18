# Linking issues

The commands behind `CLAUDE.md`'s rule that a relationship between issues is an
explicit GitHub link. Rules only: the incidents behind them are in git history.

Blocked by, parent and sub-issue, related:

```
gh api -X POST repos/parun-mtg/parun/issues/<N>/dependencies/blocked_by \
  -F issue_id="$(gh api repos/parun-mtg/parun/issues/<BLOCKER> --jq .id)"
gh api -X POST repos/parun-mtg/parun/issues/<PARENT>/sub_issues \
  -F sub_issue_id="$(gh api repos/parun-mtg/parun/issues/<CHILD> --jq .id)"
gh api graphql -f query='mutation($a: ID!, $b: ID!) {
  addRelatesTo(input: {issueId: $a, relatedIssueId: $b}) { clientMutationId }
}' -f a="$(gh api repos/parun-mtg/parun/issues/<N> --jq .node_id)" \
  -f b="$(gh api repos/parun-mtg/parun/issues/<OTHER> --jq .node_id)"
```

An issue's dependents:

```
gh api repos/parun-mtg/parun/issues/N/dependencies/blocking
```
