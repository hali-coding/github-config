# github-config

Terraform for the `hali-coding` GitHub repos, so they all have the same settings:

- The default branch only changes through pull requests. No approval is needed, and force-pushes and deletion are blocked. Nobody can bypass this, except that admins can merge a pull request in this repo when its plan fails.
- Pull requests are squash merged into one commit, with the pull request title as its message. A repo can allow other ways to merge with `allowed_merge_methods` in `repos.tf`. Titles must be [Conventional Commits](https://www.conventionalcommits.org): `.github/workflows/required.yml` in each repo checks that, and its check must pass. `require_pr_title = false` in `repos.tf` turns that off for a repo.
- Copilot reviews each pull request once, at Lite effort.
- Dependabot alerts and security updates are on. New repos also get weekly updates for the actions in their workflows.
- Workflows get a read-only token by default. They can create pull requests, which release-please needs.
- Every repo has the labels in `labels.tf`. Labels that are not listed there, such as the ones from Dependabot and release-please, are left alone.
- Public repos have private vulnerability reporting, CodeQL, secret scanning and push protection. GitHub does not offer these for private repos on a personal account.

The repos are listed in `repos.tf`. The settings are in `modules/repo`.

The security policy is `SECURITY.md` in the `.github` repo. GitHub shows it for every repo that has no `SECURITY.md` of its own. To change it, open a pull request in `.github`. The copy in `modules/repo/artifacts` is only used to create that repo.

## How changes are applied

1. Open a pull request. The `Plan / Terraform plan` check plans the change, posts the plan as a comment and saves it. Every push makes a new plan and updates the comment.
2. Read the plan and merge. The check must pass and the branch must be up to date with `main`.
3. The `Terraform apply` workflow applies exactly the saved plan. It posts the result as a second comment on the merged pull request, also when it failed or there was nothing to apply.

The plan is saved for the exact contents of the merged code, so nothing is applied if they differ. After one pull request is merged, wait for its `Terraform apply` to finish, then press "Update branch" on the others to give them a new plan. A plan made before the apply has finished fails as stale after merging.

Plans are public, like this repo. The plan files also contain the state, so they are kept in the R2 bucket, under `github-config/plans/`, and not as Actions artifacts. They are never deleted automatically.

Dependabot pull requests skip the plan, because they cannot read the secrets and only change workflow files. Pull requests from forks cannot read them either, so their check fails.

### If apply fails

- **"Saved plan is stale", or it stopped partway:** the state changed after the plan was made. Re-run the plan workflow of the merged pull request, read the updated comment, then re-run the failed apply. Do this only while that merge is the latest on `main`.
- **"No saved plan":** an admin merged without a successful plan, or the branch was behind. Apply from your own machine, as below.

### Apply from your own machine

Only do this when the workflows cannot, for example when GitHub Actions is down, the `GH_TOKEN` secret has expired, or there is no saved plan. From an up-to-date `main`:

```sh
mise run plan
mise run apply
```

Applying or importing locally changes the state, which makes the plans of open pull requests stale. Re-run their plan workflow before merging.

## Setup

Needs [mise](https://mise.jdx.dev), `jq`, and `gh` logged in with the `repo` and `workflow` scopes. Also needs a Cloudflare R2 token with Object Read & Write on the `state` bucket: copy `.env.example` to `.env` and fill in its S3 keys.

```sh
mise trust && mise install
mise run init
```

If mise is not activated in your shell, put `mise exec --` in front of the `terraform` and `scripts/` commands below.

## Tasks

| Command | What it does |
|---|---|
| `mise run init` | Downloads the providers and connects to the state |
| `mise run check` | Checks formatting and validates the configuration |
| `mise run lint` | Lints the code with tflint. Also runs on pull requests |
| `mise run plan` | Runs `lint`, then shows what would change and saves it. Also runs on pull requests |
| `mise run apply` | Asks first, then applies exactly the saved plan. Runs on merge, without asking. Locally it is only a fallback |
| `mise run save-plan` | Stores the saved plan in R2. Used by the plan workflow |
| `mise run fetch-plan` | Downloads the plan that was stored for the current commit |
| `mise run report-plan` | Posts the plan on the pull request. Only works in the plan workflow |
| `mise run report-apply` | Posts the result of apply on the merged pull request. Only works in the apply workflow |
| `mise run update-secrets` | Replaces the GitHub Actions secrets with the R2 keys from `.env` |
| `mise run update-github-token` | Helps you create a GitHub token and stores it as the `GH_TOKEN` secret |

`apply` fails if there is no saved plan, or if the state has changed since it was made. The workflows set `GH_TOKEN`, `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY` from this repo's secrets, and use `mise run --yes apply` to skip the question.

State is in the R2 bucket `state`, at `github-config/terraform.tfstate`, and is locked while Terraform runs. R2 keeps no old versions. If the state is lost, import the repos again with `scripts/import.sh`. First set `seed_files = false` on any repo Terraform created, and remove `security_policy` from `.github`, or the next apply tries to commit those files a second time.

## Update the GitHub secrets

The R2 keys are also stored as Actions secrets on this repo, for the plan and apply workflows. After changing them in `.env`, run `mise run update-secrets` to replace the secrets.

Terraform also needs a `GH_TOKEN` secret in workflows, because their built-in token only covers this repo. `mise run update-github-token` links to a filled-in form for a fine-grained token with write access to Administration, Contents, Issues and Workflows, checks the token you paste, and stores it. If the secret already exists, it lets you rotate the token, delete it and create a new one, or keep it. The token expires after 365 days, so run it again before then.

## Add a new repo

Use the `create-repo` skill rather than editing the config yourself. Open [Claude Code](https://claude.com/claude-code) in this folder and run:

```
/create-repo
```

It asks for the details, adds the repo to `repos.tf`, and checks that the plan creates that repo and changes nothing else. It then opens a pull request here. The repo is created when that is merged.

### Without Claude Code

1. Add it to `repos.tf`:

   ```hcl
   my-new-repo = {
     visibility  = "public"
     description = "What it is"
     topics      = ["example"]
     codeql      = false
   }
   ```

2. Open a pull request, check that the plan only creates this repo, and merge it. The repo starts with a README, `.github/dependabot.yml`, `.github/workflows/required.yml` and a `CLAUDE.md` with the conventions from `modules/repo/artifacts/new-repo-CLAUDE.md`. Changing those files only affects repos created afterwards. GitHub adds its own default labels, such as `bug`, and the next plan here imports them. That changes nothing on GitHub.
3. For a public repo, remove `codeql = false` in another pull request once it contains code. CodeQL needs something to analyse.

`required_checks` lists more Actions jobs that must pass before merging, besides `Required / PR title`, which every repo requires unless it sets `require_pr_title = false`. `require_up_to_date`, `allowed_merge_methods` and `admin_bypass` are described in `modules/repo/variables.tf`. Leave `seed_files` alone after creation, unless state was lost: turning it off tries to delete the starter files from the protected branch.

## Import an existing repo

1. Merge a `.github/workflows/required.yml` into it, a copy of the one in `modules/repo/artifacts`. Its check becomes required, so without the file no pull request could merge.
2. Add it to `repos.tf` with its current description, homepage and topics, and `seed_files = false`. Anything left out is cleared on the next apply.
3. Run `scripts/import.sh my-repo`. This only reads GitHub.
4. Check `mise run plan`. It should destroy and replace nothing.
5. Open a pull request, and merge it soon. Until then, plans from `main` try to destroy the imported repo, which `prevent_destroy` blocks with an error.

If the repo has several rulesets and none is called `main`, choose one with `my-repo:RULESET_ID`. The others stay in place, unmanaged.

## Make a private repo public

Terraform cannot do this in one step: the provider turns on secret scanning first, which GitHub refuses while the repo is private. Change it on GitHub, then set `visibility = "public"` in `repos.tf` in a pull request:

```sh
gh repo edit hali-coding/my-repo --visibility public --accept-visibility-change-consequences
```

Check the whole git history and the pull requests for anything private first. They become public too.

## Stop managing a repo

Remove it from state first, then from `repos.tf` in a pull request. The repo and its settings stay as they are.

```sh
terraform state rm 'module.repo["my-repo"]'
```

Deleting the entry first makes Terraform try to destroy the repo. `prevent_destroy` stops that with an error.

## Check what is live

`scripts/audit.sh OUT_DIR REPO...` saves the current settings as JSON. Run it before and after an apply and compare the two folders with `diff -r`.
