#!/usr/bin/env bash
# Replace the GH_TOKEN Actions secret on this repo with a fine-grained token
# that has only the permissions Terraform needs. GitHub has no API for creating
# tokens, so this prints a link to the filled-in form and asks for the result.
# Uses your gh login to store the secret. Never prints the token.
#
#   mise run update-github-token
set -euo pipefail

owner=hali-coding # as in providers.tf
repo=$owner/github-config
(($# == 0)) || { echo "usage: update-github-token.sh" >&2; exit 2; }

cd "$(dirname "$0")/.."

token_name="github-config terraform"

# administration: create repos and change their settings, rulesets, Dependabot,
# CodeQL, Copilot review and private vulnerability reporting. contents: commit the
# starter files to new repos. workflows: GitHub wants it for the one that is a
# workflow. issues: manage the labels.
# GitHub adds read access to metadata by itself.
url="https://github.com/settings/personal-access-tokens/new?name=${token_name// /+}"
url+="&description=Terraform+in+$repo&target_name=$owner&expires_in=365"
url+="&administration=write&contents=write&workflows=write&issues=write"

tokens_url=https://github.com/settings/personal-access-tokens

fail() {
  echo "$1: the GH_TOKEN secret was not changed" >&2
  if [[ $action != create ]]; then
    echo "If you already rotated or deleted the old token, workflows fail until you run this again." >&2
  fi
  exit 1
}

action=create
updated=$(gh secret list --repo "$repo" --json name,updatedAt \
  --jq '.[] | select(.name == "GH_TOKEN") | .updatedAt')
if [[ -n $updated ]]; then
  cat <<EOF
Warning: GH_TOKEN already exists (last set $updated).

  r  rotate it: same token and permissions, new value
  d  delete it and create a new one
  k  keep it and stop here

EOF
  read -rp "Choose r, d or k [k]: " choice
  echo
  case $choice in
    r) action=rotate ;;
    d) action=delete ;;
    k | "") echo "Kept the current token."; exit 0 ;;
    *) echo "unknown choice: nothing was changed" >&2; exit 2 ;;
  esac
fi

# GitHub has no API to rotate or delete your own token either, and does not give
# back a stored secret, so those are done in the browser too.
if [[ $action == rotate ]]; then
  cat <<EOF
1. Open this page, signed in as $owner, and click "$token_name":

   $tokens_url

2. Click "Regenerate token" and choose an expiry date up to a year away. The old
   value stops working at once.
3. Paste the new value here. It is not shown as you paste.

EOF
else
  if [[ $action == delete ]]; then
    cat <<EOF
First delete "$token_name" here. It stops working at once:

   $tokens_url

Then create the new one:

EOF
  fi
  cat <<EOF
1. Open this link, signed in as $owner:

   $url

2. Check that "All repositories" is selected under "Repository access". Terraform
   needs it to manage repos it creates later.
3. Generate the token and paste it here. It is not shown as you paste.

EOF
fi
read -rsp "Token: " token
echo

if [[ ! $token =~ ^github_pat_[A-Za-z0-9_]+$ ]]; then
  fail "not a fine-grained token (github_pat_...)"
fi

login=$(GH_TOKEN=$token gh api user --jq .login) || fail "GitHub rejected the token"
if [[ $login != "$owner" ]]; then
  fail "the token belongs to $login, not $owner"
fi

# GitHub sends the expiry date as a header, and leaves it out if there is none.
expires=$(GH_TOKEN=$token gh api -i user | tr -d '\r' |
  sed -n 's/^github-authentication-token-expiration: //Ip')

# console prints the JSON as a quoted string, hence fromjson.
repos=$(terraform console <<<'jsonencode(keys(local.repos))' | jq -r 'fromjson | .[]')

# Reading these settings needs the administration permission, on public repos too.
failed=0
for name in $repos; do
  GH_TOKEN=$token gh api "repos/$owner/$name/actions/permissions/workflow" --silent || {
    echo "no administration access to $name" >&2
    failed=1
  }
done
if ((failed)); then
  fail "check the permissions and \"All repositories\""
fi

echo "Token OK: belongs to $login, with administration access to all $(wc -w <<<"$repos") repos in repos.tf"

# Through stdin, because arguments are visible in the process list.
printf '%s' "$token" | gh secret set GH_TOKEN --repo "$repo"
echo
echo "Run this again before the token expires: ${expires:-it has no expiry date}"
