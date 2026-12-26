#!/usr/bin/env bash
# Show the saved plan on the workflow run's summary page and in a comment on the
# pull request. Each pull request has one comment, updated on every push.
#
# Needs a GH_TOKEN that can write to pull requests, and from the workflow:
#   PR_NUMBER, HEAD_SHA, JOB_STATUS
set -euo pipefail

: "${PR_NUMBER:?not set}" "${HEAD_SHA:?not set}" "${JOB_STATUS:?not set}"
: "${GITHUB_REPOSITORY:?not set}" "${GITHUB_RUN_ID:?not set}" "${GITHUB_STEP_SUMMARY:?not set}"

cd "$(dirname "$0")/.."

run_url=${GITHUB_SERVER_URL:-https://github.com}/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID

if [[ $JOB_STATUS == success ]]; then
  plan=$(terraform show -no-color github-config.tfplan)
  # "Plan: 1 to add, ...", "No changes. ...", or neither if only outputs change.
  result=$(grep -m 1 -E '^(Plan:|No changes\.)' <<<"$plan" || echo "Only outputs change.")
fi

# render MAX_BYTES
render() {
  echo "## Terraform plan"
  echo
  if [[ $JOB_STATUS != success ]]; then
    echo "**Failed** for $HEAD_SHA. See the [workflow run]($run_url)."
    return
  fi
  echo "**$result**"
  echo
  echo "For $HEAD_SHA. Merging applies exactly this plan. [Workflow run]($run_url)"
  echo
  echo "<details><summary>Show plan</summary>"
  echo
  # Ten backticks, so that backticks in the plan cannot end the block.
  echo '``````````text'
  if (($(wc -c <<<"$plan") > $1)); then
    # iconv drops a character that was cut in half.
    head -c "$1" <<<"$plan" | iconv -c -f UTF-8 -t UTF-8
    echo
    echo "[cut off here: the rest is in the log of the workflow run]"
  else
    echo "$plan"
  fi
  echo '``````````'
  echo
  echo "</details>"
}

# GitHub allows 1 MiB for a summary and 65536 characters for a comment.
render 1000000 >>"$GITHUB_STEP_SUMMARY"
render 60000 | gh pr comment "$PR_NUMBER" --repo "$GITHUB_REPOSITORY" \
  --edit-last --create-if-none --body-file -
