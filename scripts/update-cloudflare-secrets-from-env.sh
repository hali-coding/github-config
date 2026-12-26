#!/usr/bin/env bash
# Copy the R2 keys from .env to this repo's GitHub Actions secrets, replacing
# the ones there. Run it after changing the keys. Never prints the values.
#
#   mise run update-secrets
set -euo pipefail

repo=hali-coding/github-config
(($# == 0)) || { echo "usage: update-cloudflare-secrets-from-env.sh" >&2; exit 2; }

cd "$(dirname "$0")/.."
[[ -f .env ]] || { echo ".env not found: copy .env.example and fill it in" >&2; exit 1; }

# Only the named keys are read, so nothing else in .env is ever uploaded.
read_key() {
  local name=$1 length=$2 value
  value=$(sed -n "s/^$name=//p" .env | tail -n 1 | tr -d "\"'\r")
  if [[ ! $value =~ ^[0-9a-f]{$length}$ ]]; then
    echo "$name in .env must be $length hex characters: use the S3 keys, not the cfut_ token" >&2
    return 1
  fi
  printf '%s' "$value"
}

# Check both before uploading either, so a bad .env changes nothing.
id=$(read_key AWS_ACCESS_KEY_ID 32)
secret=$(read_key AWS_SECRET_ACCESS_KEY 64)

# Through stdin, because arguments are visible in the process list.
printf '%s' "$id" | gh secret set AWS_ACCESS_KEY_ID --repo "$repo"
printf '%s' "$secret" | gh secret set AWS_SECRET_ACCESS_KEY --repo "$repo"

gh secret list --repo "$repo"

echo
echo "Note: this script does not set the GitHub token (GH_TOKEN) that Terraform needs"
echo "in workflows. For that, run: mise run update-github-token"
