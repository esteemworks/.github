#!/usr/bin/env bash
# Deletes session branches that main contains completely. A branch with its own commits or an open pull request stays.
set -euo pipefail
main=$(gh api "repos/$REPO" --jq .default_branch)
gh api --paginate "repos/$REPO/branches?per_page=100" --jq '.[] | select(.protected | not) | .name' | while read -r n; do
  [ "$n" != "$main" ] || continue
  ok=; for p in $PREFIXES; do case "$n" in "$p"*) ok=1 ;; esac; done
  [ -n "$ok" ] || { echo "stays, not a session branch: $n"; continue; }
  ref=$(jq -rn --arg n "$n" '$n | @uri')
  ahead=$(gh api "repos/$REPO/compare/$main...$ref" --jq .ahead_by)
  [ "$ahead" = 0 ] || { echo "::warning::stays, $ahead commit(s) are not on $main: $n"; continue; }
  prs=$(gh api "repos/$REPO/pulls?state=open&per_page=100" --jq "[.[] | select(.head.ref == \"$n\")] | length")
  [ "$prs" = 0 ] || { echo "stays, open pull request: $n"; continue; }
  gh api -X DELETE "repos/$REPO/git/refs/heads/$n" > /dev/null
  echo "deleted, all on $main: $n"
done
