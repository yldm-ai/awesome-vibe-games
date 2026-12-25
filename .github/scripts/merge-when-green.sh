#!/usr/bin/env bash
# Lands a bot's pull request with no one in the loop: records on the commit, as the status `check` that the branch protection of main requires, that the calling workflow has checked it, merges, and starts the deploy, which a merge made with the workflow's token does not start by itself. No CI runs on the pull request, so call this only after typecheck and the tests have passed on the same files. A conflict, or a branch that has moved on since, leaves the pull request open and fails the calling job.
#
#     .github/scripts/merge-when-green.sh <branch>
#
# Needs GH_TOKEN and GH_REPO, and the calling workflow's permissions to include actions: write, contents: write, pull-requests: write and statuses: write.
set -euo pipefail
branch="$1"
sha=$(git rev-parse HEAD)
gh api "repos/$GH_REPO/statuses/$sha" -f state=success -f context=check -f description='Checked by the workflow that opened the pull request' -f target_url="$GITHUB_SERVER_URL/$GH_REPO/actions/runs/$GITHUB_RUN_ID" > /dev/null
# Right after the push GitHub may not have worked out yet whether the pull request can be merged, so this tries for a minute.
merged=''
for _ in $(seq 1 12); do
	if gh pr merge "$branch" --squash --delete-branch --match-head-commit "$sha"; then
		merged=yes
		break
	fi
	sleep 5
done
if [ -z "$merged" ]; then
	echo "::error::The pull request of $branch could not be merged"
	exit 1
fi
gh workflow run deploy.yml --ref main
