# github-config

Terraform for the `hali-coding` GitHub repos, so they all have the same settings:

- The default branch only changes through pull requests. No approval is needed, nobody can bypass it, and force-pushes and deletion are blocked.
- Copilot reviews each pull request once, at Lite effort.
- Dependabot alerts and security updates are on. New repos also get weekly updates for the actions in their workflows.
- Workflows get a read-only token by default. They can create pull requests, which release-please needs.
- Public repos have CodeQL, secret scanning and push protection. GitHub does not offer these for private repos on a personal account.

The repos are listed in `repos.tf`. The settings are in `modules/repo`.

## Setup

Needs [mise](https://mise.jdx.dev), `jq`, and `gh` logged in with the `repo` scope. Also needs a Cloudflare R2 token with Object Read & Write on the `state` bucket: copy `.env.example` to `.env` and fill in its S3 keys.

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
| `mise run lint` | Lints the code with tflint. Also runs on pull requests and pushes to `main` |
| `mise run plan` | Runs `lint`, then shows what would change and saves it |
| `mise run apply` | Asks first, then applies exactly the saved plan |
| `mise run update-secrets` | Replaces the GitHub Actions secrets with the R2 keys from `.env` |
| `mise run update-github-token` | Helps you create a GitHub token and stores it as the `GH_TOKEN` secret |

`apply` fails if there is no saved plan, or if the state has changed since it was made. In a workflow, set `GH_TOKEN`, `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY`, and use `mise run --yes apply` to skip the question.

State is in the R2 bucket `state`, at `github-config/terraform.tfstate`, and is locked while Terraform runs. R2 keeps no old versions. If the state is lost, import the repos again with `scripts/import.sh`. First set `seed_files = false` on any repo Terraform created, or the next apply tries to commit its starter files a second time.

## Update the GitHub secrets

The R2 keys are also stored as Actions secrets on this repo, for workflows. After changing them in `.env`, run `mise run update-secrets` to replace the secrets.

Terraform also needs a `GH_TOKEN` secret in workflows, because their built-in token only covers this repo. `mise run update-github-token` links to a filled-in form for a fine-grained token with write access to Administration and Contents, checks the token you paste, and stores it. If the secret already exists, it lets you rotate the token, delete it and create a new one, or keep it. The token expires after 365 days, so run it again before then.

## Add a new repo

Use the `create-repo` skill rather than editing the config yourself. Open [Claude Code](https://claude.com/claude-code) in this folder and run:

```
/create-repo
```

It asks for the details, adds the repo to `repos.tf`, and checks that the plan creates that repo and changes nothing else. After you approve, it applies the plan and opens a pull request here.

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

2. Run `mise run plan`, then `mise run apply`. The repo starts with a README, `.github/dependabot.yml` and a `CLAUDE.md` with the conventions from `modules/repo/artifacts/new-repo-CLAUDE.md`. Changing that file only affects repos created afterwards.
3. For a public repo, remove `codeql = false` and apply again once it contains code. CodeQL needs something to analyse.

`required_checks` lists the Actions jobs that must pass before merging. Leave `seed_files` alone after creation, unless state was lost: turning it off tries to delete the starter files from the protected branch.

## Import an existing repo

1. Add it to `repos.tf` with its current description, homepage and topics, and `seed_files = false`. Anything left out is cleared on the next apply.
2. Run `scripts/import.sh my-repo`. This only reads GitHub.
3. Check `mise run plan` before applying. It should destroy and replace nothing.

If the repo has several rulesets and none is called `main`, choose one with `my-repo:RULESET_ID`. The others stay in place, unmanaged.

## Make a private repo public

Terraform cannot do this in one step: the provider turns on secret scanning first, which GitHub refuses while the repo is private. Change it on GitHub, then set `visibility = "public"` in `repos.tf` and apply:

```sh
gh repo edit hali-coding/my-repo --visibility public --accept-visibility-change-consequences
```

Check the whole git history and the pull requests for anything private first. They become public too.

## Stop managing a repo

Remove it from state first, then from `repos.tf`. The repo and its settings stay as they are.

```sh
terraform state rm 'module.repo["my-repo"]'
```

Deleting the entry first makes Terraform try to destroy the repo. `prevent_destroy` stops that with an error.

## Check what is live

`scripts/audit.sh OUT_DIR REPO...` saves the current settings as JSON. Run it before and after an apply and compare the two folders with `diff -r`.
