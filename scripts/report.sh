#!/usr/bin/env bash
# Show a plan or the result of an apply on the workflow run's summary page and in
# a comment on the pull request. A pull request gets at most one comment of each
# kind, which later runs update.
#
#   scripts/report.sh plan     the saved plan, github-config.tfplan
#   scripts/report.sh apply    the output of apply, github-config.apply.log
#
# Needs a GH_TOKEN that can write to pull requests, and from the workflow:
#   JOB_STATUS, and for a plan PR_NUMBER and HEAD_SHA
set -euo pipefail

kind=${1:-}
[[ $# == 1 && $kind =~ ^(plan|apply)$ ]] || { echo "usage: report.sh plan|apply" >&2; exit 2; }
: "${JOB_STATUS:?not set}" "${GITHUB_REPOSITORY:?not set}" "${GITHUB_RUN_ID:?not set}"
: "${GITHUB_SHA:?not set}" "${GITHUB_STEP_SUMMARY:?not set}"

cd "$(dirname "$0")/.."

title="## Terraform $kind"
repo_url=${GITHUB_SERVER_URL:-https://github.com}/$GITHUB_REPOSITORY
run_link="[Workflow run]($repo_url/actions/runs/$GITHUB_RUN_ID)"

# details SUMMARY TEXT MAX_BYTES
details() {
  echo "<details><summary>$1</summary>"
  echo
  # Ten backticks, so that backticks in the text cannot end the block.
  echo '``````````text'
  if (($(wc -c <<<"$2") > $3)); then
    # iconv drops a character that was cut in half.
    head -c "$3" <<<"$2" | iconv -c -f UTF-8 -t UTF-8
    echo
    echo "[cut off here: the rest is in the log of the workflow run]"
  else
    echo "$2"
  fi
  echo '``````````'
  echo
  echo "</details>"
}

# render_plan MAX_BYTES
render_plan() {
  echo "$title"
  echo
  if [[ $JOB_STATUS != success ]]; then
    echo "❌ **Failed** for $HEAD_SHA. $run_link"
    return
  fi
  echo "**$result**"
  echo
  echo "For $HEAD_SHA. Merging applies exactly this plan. $run_link"
  echo
  details "Show plan" "$text" "$1"
}

# render_apply MAX_BYTES
render_apply() {
  echo "$title"
  echo
  if [[ $JOB_STATUS != success ]]; then
    if [[ -z $text ]]; then
      echo "❌ **Failed before anything was applied.**"
    elif [[ -z $changes ]]; then
      echo "❌ **Failed.** No changes were completed."
    else
      echo "❌ **Failed.** The changes below were completed before it stopped."
    fi
    echo
    echo "See [If apply fails]($repo_url#if-apply-fails) for what to do."
  elif [[ -z $text ]]; then
    echo "✅ **Nothing to apply.**"
  else
    echo "✅ **$result**"
  fi
  echo
  echo "For $GITHUB_SHA. $run_link"
  if [[ -n $changes ]]; then
    echo
    echo "| Change | Resource | Time |"
    echo "|---|---|---|"
    # A new repo has eight, so this only cuts off very large applies.
    head -n 100 <<<"$changes"
    if (($(wc -l <<<"$changes") > 100)); then
      echo
      echo "Only the first 100 are listed."
    fi
  fi
  if [[ -n $text ]]; then
    echo
    details "Show output" "$text" "$1"
  fi
}

text=
changes=
if [[ $kind == plan ]]; then
  : "${PR_NUMBER:?not set}" "${HEAD_SHA:?not set}"
  if [[ $JOB_STATUS == success ]]; then
    text=$(terraform show -no-color github-config.tfplan)
    # "Plan: 1 to add, ...", "No changes. ...", or neither if only outputs change.
    result=$(grep -m 1 -E '^(Plan:|No changes\.)' <<<"$text" || echo "Only outputs change.")
  fi
else
  # There is no log if apply was skipped or an earlier step failed.
  if [[ -f github-config.apply.log ]]; then
    # Without colours and mise's own lines.
    text=$(sed -E -e 's/\x1b\[[0-9;]*m//g' -e '/^\[apply\] /d' github-config.apply.log)
    result=$(grep -m 1 '^Apply complete!' <<<"$text" || echo "Apply complete!")
    # From "ADDRESS: Creation complete after 1s [id=...]" to a table row.
    # shellcheck disable=SC2016 # the backticks are for Markdown
    changes=$(sed -nE \
      -e 's/^(.+): Creation complete after ([^ ]+).*/| Created | `\1` | \2 |/p' \
      -e 's/^(.+): Modifications complete after ([^ ]+).*/| Changed | `\1` | \2 |/p' \
      -e 's/^(.+): Destruction complete after ([^ ]+).*/| Destroyed | `\1` | \2 |/p' \
      <<<"$text")
  fi
  # The pull request that this commit merged. Empty if there is none.
  PR_NUMBER=$(gh api "repos/$GITHUB_REPOSITORY/commits/$GITHUB_SHA/pulls" \
    --jq "map(select(.merge_commit_sha == \"$GITHUB_SHA\")) | .[0].number // empty")
fi

# GitHub allows 1 MiB for a summary and 65536 characters for a comment.
"render_$kind" 900000 >>"$GITHUB_STEP_SUMMARY"

if [[ -z $PR_NUMBER ]]; then
  echo "No pull request to comment on."
  exit
fi
if [[ $kind == apply && $JOB_STATUS == success && -z $text ]]; then
  echo "Nothing was applied, so there is nothing to comment."
  exit
fi

body=$("render_$kind" 45000)
comment=$(gh api --paginate "repos/$GITHUB_REPOSITORY/issues/$PR_NUMBER/comments" --jq "
  .[] | select(.user.login == \"github-actions[bot]\")
  | select(.body | startswith(\"$title\")) | .id" | tail -n 1)
if [[ -n $comment ]]; then
  gh api --method PATCH "repos/$GITHUB_REPOSITORY/issues/comments/$comment" \
    -F body=@- --jq .html_url <<<"$body"
else
  gh pr comment "$PR_NUMBER" --repo "$GITHUB_REPOSITORY" --body-file - <<<"$body"
fi
