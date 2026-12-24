#!/usr/bin/env bash
# CI helper: succeeds when commit $SHA of $REPO (owner/name) is the merge commit of a merged
# pull request, fails otherwise. Used on pushes to main by ci.yml (makes direct pushes visible)
# and publish_apk.yml (never publishes them). Needs GH_TOKEN with pull-requests: read.
# docs/DEV_WORKFLOW.md
set -euo pipefail
: "${REPO:?REPO (owner/name) is required}" "${SHA:?SHA is required}"

for attempt in 1 2 3; do
  count="$(gh api "repos/$REPO/commits/$SHA/pulls" \
    --jq "map(select(.merged_at != null and .merge_commit_sha == \"$SHA\")) | length")"
  if [[ "$count" != "0" ]]; then
    echo "$SHA was merged through a pull request."
    exit 0
  fi
  sleep $((attempt * 10))
done
echo "::error::$SHA reached main without a pull request. Work on a feature branch and merge" \
  "through a pull request (docs/DEV_WORKFLOW.md)."
exit 1
