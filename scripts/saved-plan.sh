#!/usr/bin/env bash
# Keep the saved plan in the R2 state bucket between the pull request that made
# it and the merge that applies it. Not in an Actions artifact: this repo is
# public, so anyone could download it, and a plan contains the state.
#
#   scripts/saved-plan.sh save     upload github-config.tfplan
#   scripts/saved-plan.sh fetch    download the plan made for this exact code
#
# Plans are stored by git tree, a hash of all files in the commit. A pull request
# that is up to date with main has the same tree before and after merging,
# however it is merged.
set -euo pipefail

usage() { echo "usage: saved-plan.sh save|fetch" >&2; exit 2; }
(($# == 1)) || usage

cd "$(dirname "$0")/.."

plan=github-config.tfplan
tree=$(git rev-parse 'HEAD^{tree}')
bucket=$(sed -n 's/^bucket *= *"\(.*\)"$/\1/p' backend.hcl)
endpoint=$(sed -n 's/^endpoints.*"\(https:[^"]*\)".*/\1/p' backend.hcl)
url=$endpoint/$bucket/github-config/plans/$tree.tfplan

: "${AWS_ACCESS_KEY_ID:?not set}" "${AWS_SECRET_ACCESS_KEY:?not set}"

# Prints the HTTP status. The keys go through stdin, because arguments are
# visible in the process list.
r2() {
  printf 'user = "%s:%s"\n' "$AWS_ACCESS_KEY_ID" "$AWS_SECRET_ACCESS_KEY" |
    curl -K - --silent --show-error --retry 3 --max-time 60 \
      --aws-sigv4 "aws:amz:auto:s3" --write-out '%{http_code}' "$@" "$url"
}

# Tells the workflow whether to run apply.
result() {
  echo "$2"
  if [[ -n ${GITHUB_OUTPUT:-} ]]; then
    echo "apply=$1" >>"$GITHUB_OUTPUT"
  fi
}

save() {
  # Otherwise the plan would be stored under code it was not made from. Of the
  # files git does not track, only the ones Terraform reads matter.
  local untracked
  untracked=$(git ls-files --others -- '*.tf' '*.tf.json' '*.tfvars' '*.tfvars.json' modules ':!.terraform')
  if [[ -n $untracked ]] || ! git diff --quiet HEAD; then
    echo "commit your changes first: the plan is stored by commit contents" >&2
    exit 1
  fi
  local status
  status=$(r2 --output /dev/null --upload-file "$plan")
  if [[ $status != 200 ]]; then
    echo "could not save the plan: R2 answered $status" >&2
    exit 1
  fi
  echo "Saved the plan for tree $tree"
}

fetch() {
  rm -f "$plan" # so that a failure never leaves an older plan to apply
  # Not local: the trap runs after this function has returned.
  download=$(mktemp)
  trap 'rm -f "$download"' EXIT

  local status applyable
  status=$(r2 --output "$download")
  case $status in
    200) ;;
    404)
      # Dependabot pull requests get no plan, and only change workflow files.
      if [[ -n ${BEFORE:-} ]] && git diff --quiet "$BEFORE" HEAD -- . ':!.github'; then
        result false "No saved plan, but only .github changed: nothing to apply."
        return
      fi
      cat >&2 <<EOF
No saved plan for tree $tree.

The merged code is not what a pull request planned. This happens when a pull
request is merged while its plan failed or its branch was behind main. Nothing
was applied. To apply it from your own machine, on an up-to-date main:

  mise run plan
  mise run apply
EOF
      exit 1
      ;;
    *)
      echo "could not fetch the plan: R2 answered $status" >&2
      exit 1
      ;;
  esac
  cp "$download" "$plan"

  # Applying an empty plan still writes state, which makes other plans stale.
  applyable=$(terraform show -json "$plan" | jq .applyable)
  case $applyable in
    true) result true "Fetched the plan for tree $tree" ;;
    false) result false "Fetched the plan for tree $tree: it changes nothing." ;;
    *) echo "cannot read the plan for tree $tree" >&2; exit 1 ;;
  esac
}

case $1 in
  save) save ;;
  fetch) fetch ;;
  *) usage ;;
esac
