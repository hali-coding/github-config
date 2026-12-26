---
name: create-repo
description: Create a new GitHub repo through this Terraform configuration, by interviewing the user for its name, visibility, description and settings. Use when the user wants a new, additional or blank GitHub repo or project repo. Not for bringing in a repo that already exists on GitHub (see "Import an existing repo" in README.md) or for changing one already in repos.tf.
---

# Create a repo

Repos are created by adding an entry to `repos.tf` and applying it, never with `gh repo create` or on the GitHub website. Every repo gets the shared settings in `modules/repo`. This skill collects what differs per repo.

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

- **`codeql`**: set `codeql = false` for a public repo, because CodeQL needs code to analyse. It is removed later, see step 5. Leave it out for a private repo.
- **`required_checks`**: leave it out. A required check that no workflow reports blocks every pull request. Add it once the workflow exists.
- **`seed_files`**: leave it out, so the repo starts with a `dependabot.yml` and a `CLAUDE.md` (Conventional Commits, mise, release-please, actions pinned by SHA).

If they want something the shared settings do not allow, such as direct pushes to `main`, say that it would change every repo in `modules/repo`. Do not work around it.

## 2. Check

- The name is free: `gh repo view hali-coding/NAME` must fail with "Could not resolve to a Repository", and `repos.tf` must have no such entry. If the repo exists, stop and point to the import steps in README.md.
- The folder is on an up-to-date `main` with no uncommitted changes to tracked files. If not, ask before switching.

## 3. Plan

1. Create the branch `add-NAME`.
2. Add the entry to `repos.tf`, in alphabetical order, leaving out settings that keep their default.
3. Run:

   ```sh
   mise run check
   mise run plan
   mise exec -- scripts/check-new-repo.sh NAME
   ```

The last command fails if the plan does anything besides creating this repo. If so, stop and show the user what else would change. Do not use `-target` to get around it.

## 4. Confirm and apply

Show the user the final entry and ask them to approve creating the repo. State the visibility in the question. Apply only after a clear yes:

```sh
mise run --yes apply
```

Then run `mise run plan` again. It must report no changes. If the apply fails partway, show the error and plan again before doing anything else: part of the repo may already exist.

## 5. Finish

1. Commit `repos.tf`, push the branch and open a pull request in this repo. `main` only accepts pull requests. Leave merging to the user. Until it is merged, a plan from `main` tries to destroy the new repo, which `prevent_destroy` blocks with an error.
2. Give the user the repo's URL, the clone command and the pull request.
3. Tell them:
   - The new repo's `main` only accepts pull requests too, including for the first code.
   - Its first Dependabot run fails until it has a workflow. That is harmless.
   - For a public repo: once it contains code, remove `codeql = false` and apply again.
