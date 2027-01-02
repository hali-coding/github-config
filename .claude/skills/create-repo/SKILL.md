---
name: create-repo
description: Create a new GitHub repo through this Terraform configuration, by interviewing the user for its name, visibility, description and settings. Use when the user wants a new, additional or blank GitHub repo or project repo. Not for bringing in a repo that already exists on GitHub (see "Import an existing repo" in README.md) or for changing one already in repos.tf.
---

# Create a repo

Repos are created by adding an entry to `repos.tf` in a pull request. Merging it makes the `Terraform apply` workflow create the repo. Never create one with `gh repo create` or on the GitHub website. `mise run apply` on this machine is a fallback for when the workflow cannot do it, see step 6. Every repo gets the shared settings in `modules/repo`. This skill collects what differs per repo.

## 1. Interview

Skip anything the user has already told you. Ask in plain text for the name and what the repo is for, then use AskUserQuestion for the choices. Suggest a value wherever you can.

| Setting | What to ask or decide |
|---|---|
| Name | Required. Letters, digits, `-`, `_` and `.` only. Suggest one if they only describe the project. |
| `visibility` | Required, and always the user's explicit choice. Never assume it. Mention that private repos get no CodeQL, secret scanning or push protection on this account. |
| `description` | Required. Draft one sentence from the purpose and let them correct it. |
| `topics` | Optional. Suggest three to five: lowercase letters, digits and hyphens. |
| `homepage` | Optional. Ask only if the project has a website. |

Do not ask about these. Tell the user what happens instead:

- **`codeql`**: set `codeql = false` for a public repo, because CodeQL needs code to analyse. It is removed later, see step 7. Leave it out for a private repo.
- **`required_checks`**: leave it out. A required check that no workflow reports blocks every pull request. Add it once the workflow exists. `Required / PR title` is always required, and the repo starts with the workflow for it.
- **`seed_files`**: leave it out, so the repo starts with a `dependabot.yml`, a `required.yml` that checks pull request titles, and a `CLAUDE.md` (Conventional Commits, mise, release-please, actions pinned by SHA).

If they want something the shared settings do not allow, such as direct pushes to `main`, say that it would change every repo in `modules/repo`. Do not work around it.

## 2. Check

- The name is free: `gh repo view hali-coding/NAME` must fail with "Could not resolve to a Repository", and `repos.tf` must have no such entry. If the repo exists, stop and point to the import steps in README.md.
- The folder is on an up-to-date `main` with no uncommitted changes to tracked files. If not, ask before switching.

## 3. Plan locally

This finds problems before anything is public.

1. Create the branch `add-NAME`.
2. Add the entry to `repos.tf`, in alphabetical order, leaving out settings that keep their default.
3. Run:

   ```sh
   mise run check
   mise run plan
   mise exec -- scripts/check-new-repo.sh NAME
   ```

The last command fails if the plan does anything besides creating this repo. If so, stop and show the user what else would change. Do not use `-target` to get around it.

## 4. Open the pull request

This repo is public, so the pull request shows the name and description of the new repo, private or not. Show the user the final entry, say this, and get a clear yes before pushing.

1. Commit `repos.tf`, push the branch and open a pull request in this repo.
2. Wait for the plan: `gh pr checks PR --watch`. The checks can take a few seconds to appear. `Plan / Terraform plan` must pass.
3. Check the plan that the workflow saved, which is the one that will be applied:

   ```sh
   mise run fetch-plan
   mise exec -- scripts/check-new-repo.sh NAME
   ```

If `fetch-plan` finds no plan although the check passed, `main` has moved on. Wait until no `Apply` run is in progress (`gh run list --workflow apply.yml`), because a plan made during one goes stale. Then run `gh pr update-branch PR`, wait for the new plan, `git pull`, and check again.

## 5. Merge

Give the user the pull request link and tell them that merging creates the repo. State the visibility. Ask whether they want to merge it themselves or have you do it. Merge only after a clear yes:

```sh
gh pr merge PR --squash
```

Never use `--admin`. It skips the plan check, and then there is no plan to apply.

## 6. Wait for the repo

1. Find the `Apply` run for the merged commit and wait for it. It can take some seconds to appear, so list again if there is none:

   ```sh
   gh pr view PR --json mergeCommit --jq .mergeCommit.oid
   gh run list --workflow apply.yml --commit SHA
   gh run watch RUN_ID --exit-status
   ```

2. Check the result: `gh repo view hali-coding/NAME --json visibility,url`.
3. Switch back to `main` and pull. `mise run plan` must report nothing to add, change or destroy. It does list the labels GitHub added to the new repo as imports. The next pull request here applies those.

If the apply fails, show the error with `gh run view RUN_ID --log-failed`. Part of the repo may already exist. Once the cause is fixed, and while this merge is still the latest on `main`:

1. Re-run the plan of the pull request: `gh run list --workflow plan.yml --branch add-NAME`, then `gh run rerun PLAN_RUN_ID`.
2. When it has passed, show the user the updated plan and get a clear yes.
3. Re-run the apply: `gh run rerun RUN_ID`.

Only if the workflow cannot do it, for example because Actions is down, the `GH_TOKEN` secret has expired or there is no saved plan, apply from this machine instead. Explain why it is needed. On an up-to-date `main`, run `mise run plan`, show the user the plan, and only after a clear yes run `mise run --yes apply`.

## 7. Finish

Give the user the repo's URL and the clone command, and tell them:

- The new repo's `main` only accepts pull requests too, including for the first code.
- Pull request titles must be Conventional Commits, and merging is squash only.
- For a public repo: once it contains code, remove `codeql = false` in another pull request here.
