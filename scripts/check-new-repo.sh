#!/usr/bin/env bash
# Check that the saved plan only creates one new repo and touches nothing else.
#
#   mise run plan && scripts/check-new-repo.sh REPO
set -euo pipefail

repo=${1:?usage: check-new-repo.sh REPO}
cd "$(dirname "$0")/.."

plan=$(terraform show -json github-config.tfplan)

other=$(jq -r --arg prefix "module.repo[\"$repo\"]." '
  .resource_changes[]
  | select(.change.actions != ["no-op"])
  | select((.address | startswith($prefix) | not) or .change.actions != ["create"])
  | "\(.change.actions | join("+"))  \(.address)"' <<<"$plan")
if [[ -n $other ]]; then
  printf 'The plan does more than create %s:\n%s\n' "$repo" "$other" >&2
  exit 1
fi

if ! jq -e --arg address "module.repo[\"$repo\"].github_repository.this" '
  any(.resource_changes[]; .address == $address and .change.actions == ["create"])' \
  <<<"$plan" >/dev/null; then
  echo "The plan does not create $repo." >&2
  exit 1
fi

echo "The plan only creates $repo."
