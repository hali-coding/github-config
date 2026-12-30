#!/usr/bin/env bash
# Dump the live settings Terraform manages, one JSON file per repo.
# GET requests only: this never changes anything on GitHub.
#
#   scripts/audit.sh OUT_DIR REPO...
set -euo pipefail

export OWNER=hali-coding # as in providers.tf
export OUT=${1:?usage: audit.sh OUT_DIR REPO...}
shift
(($#)) || { echo "usage: audit.sh OUT_DIR REPO..." >&2; exit 2; }
mkdir -p "$OUT"

get() {
  gh api --method GET -H 'X-GitHub-Api-Version: 2026-03-10' "$@"
}

audit() {
  local repo=$1 r="repos/$OWNER/$1" id ids alerts codeql
  {
    get "$r" --jq '{repository: {name, description, homepage, topics, visibility,
      default_branch, archived, is_template, has_issues, has_wiki, has_projects,
      has_discussions, allow_merge_commit, allow_squash_merge, allow_rebase_merge,
      allow_auto_merge, allow_update_branch, delete_branch_on_merge,
      squash_merge_commit_title, squash_merge_commit_message, merge_commit_title,
      merge_commit_message, web_commit_signoff_required, security_and_analysis}}'
    # Assigned first, because a failure inside "for ... in $(...)" goes unnoticed.
    ids=$(get "$r/rulesets" --jq '.[].id')
    for id in $ids; do
      get "$r/rulesets/$id" --jq '{ruleset: {id, name, enforcement, target, conditions,
        bypass_actors, rules, updated_at}}'
    done
    # 204 means on and 404 means off, so any other failure must not look like "off".
    if alerts=$(get -i "$r/vulnerability-alerts" 2>&1); then
      echo '{"dependabot_alerts": true}'
    elif grep -q '^HTTP/[0-9.]* 404' <<<"$alerts"; then
      echo '{"dependabot_alerts": false}'
    else
      echo "$repo: cannot read vulnerability alerts" >&2
      return 1
    fi
    get "$r/automated-security-fixes" --jq '{dependabot_security_updates: .}'
    get "$r/copilot/code-review/settings" --jq '{copilot_review: .}'
    # Private repos cannot have code scanning. Any other failure is an error.
    if codeql=$(get "$r/code-scanning/default-setup" --jq '{codeql: .}' 2>&1); then
      echo "$codeql"
    elif [[ $codeql == *"Code scanning is not enabled for this repository"* ]]; then
      echo '{"codeql": "unavailable"}'
    else
      echo "$repo: cannot read CodeQL setup: $codeql" >&2
      return 1
    fi
    # Only public repos have private vulnerability reporting.
    if [[ $(get "$r" --jq .visibility) == public ]]; then
      get "$r/private-vulnerability-reporting" --jq '{private_vulnerability_reporting: .enabled}'
    fi
    get --paginate "$r/labels?per_page=100" --jq '.[] | select(.name | startswith("security:"))
      | {name, color, description}' | jq -s '{security_labels: .}'
    get "$r/actions/permissions/workflow" --jq '{workflow_permissions: .}'
  } | jq -S -s . >"$OUT/$repo.json"
}
export -f get audit

printf '%s\n' "$@" | xargs -P 4 -I{} bash -euo pipefail -c 'audit "$1"' _ {}
