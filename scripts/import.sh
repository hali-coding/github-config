#!/usr/bin/env bash
# Bring existing repos into Terraform state. Reads GitHub and writes only to
# state, so nothing changes on GitHub. Anything already in state is skipped.
#
#   scripts/import.sh REPO[:RULESET_ID]...
#
# Add the repo to repos.tf first. Without RULESET_ID the ruleset named "main" is
# used, or else the only one there is. A repo with no ruleset gets one on apply.
set -euo pipefail

owner=hali-coding # as in providers.tf
(($#)) || { echo "usage: import.sh REPO[:RULESET_ID]..." >&2; exit 2; }

cd "$(dirname "$0")/.."

in_state=$(terraform state list 2>/dev/null || true)

# console prints the JSON as a quoted string, hence fromjson.
repos=$(terraform console <<<'jsonencode(local.repos)' | jq -c fromjson)

import() {
  local address=$1 id=$2
  if grep -qxF -- "$address" <<<"$in_state"; then
    echo "skip    $address"
    return
  fi
  echo "import  $address"
  terraform import -input=false -no-color "$address" "$id" >/dev/null
  in_state+=$'\n'$address # so that a repo listed twice is skipped
}

find_ruleset() {
  gh api "repos/$owner/$1/rulesets?includes_parents=false" --jq '
    (map(select(.name == "main")) | first) as $main
    | if $main then $main.id
      elif length == 1 then .[0].id
      elif length == 0 then empty
      else error("several rulesets and none is named main: pass REPO:RULESET_ID")
      end'
}

for arg in "$@"; do
  repo=${arg%%:*}
  module="module.repo[\"$repo\"]"
  api="/repos/$owner/$repo"

  if ! jq -e --arg repo "$repo" 'has($repo)' <<<"$repos" >/dev/null; then
    echo "$repo is not in repos.tf: add it there first" >&2
    exit 1
  fi

  if [[ $arg == *:* ]]; then
    ruleset=${arg#*:}
  else
    ruleset=$(find_ruleset "$repo")
  fi

  import "$module.github_repository.this" "$repo"
  import "$module.github_repository_vulnerability_alerts.this" "$repo"
  import "$module.github_repository_dependabot_security_updates.this" "$repo"
  import "$module.github_workflow_repository_permissions.this" "$repo"

  if [[ -n $ruleset ]]; then
    import "$module.github_repository_ruleset.main" "$repo:$ruleset"
  else
    echo "none    $module.github_repository_ruleset.main (apply will create it)"
  fi

  # Creating a label that already exists fails, so these have to be imported.
  # Private vulnerability reporting does not: turning it on twice is harmless.
  labels=$(gh api --paginate "repos/$owner/$repo/labels?per_page=100" \
    --jq '.[].name | select(IN("security:low", "security:medium", "security:high", "security:critical"))')
  for label in $labels; do
    import "$module.github_issue_label.security[\"$label\"]" "$repo:$label"
  done

  path=$api/copilot/code-review/settings
  import "$module.restful_resource.copilot_review" "$(jq -nc --arg path "$path" '{
    id: $path, path: $path, body: {review_effort: null},
    read_response_template: "{\"review_effort\": \"$(body.review_effort.configured)\"}"}')"

  # Same condition as the CodeQL resource in modules/repo.
  if jq -e --arg repo "$repo" '.[$repo] | .visibility == "public" and .codeql != false' \
    <<<"$repos" >/dev/null; then
    path=$api/code-scanning/default-setup
    import "$module.restful_resource.codeql[0]" "$(jq -nc --arg path "$path" '{
      id: $path, path: $path, body: {state: null}}')"
  fi
done
