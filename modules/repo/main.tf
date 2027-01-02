locals {
  public = var.visibility == "public"

  # The GitHub App that reports the results of Actions jobs.
  github_actions_app_id = 15368

  # .github/workflows/required.yml reports the check on the title.
  required_checks = setunion(var.require_pr_title ? ["Required / PR title"] : [], var.required_checks)

  # GitHub's fixed ID for the admin role.
  admin_role_id = 5
}

resource "github_repository" "this" {
  name         = var.name
  description  = var.description
  homepage_url = var.homepage
  visibility   = var.visibility
  topics       = var.topics

  has_issues   = true
  has_projects = false
  has_wiki     = false

  allow_merge_commit = contains(var.allowed_merge_methods, "merge")
  allow_squash_merge = contains(var.allowed_merge_methods, "squash")
  allow_rebase_merge = contains(var.allowed_merge_methods, "rebase")

  # Squash and merge commits get the pull request title as their message. The
  # title is checked, the commits on the branch are not, so those are left out.
  squash_merge_commit_title   = "PR_TITLE"
  squash_merge_commit_message = "BLANK"
  merge_commit_title          = contains(var.allowed_merge_methods, "merge") ? "PR_TITLE" : null
  merge_commit_message        = contains(var.allowed_merge_methods, "merge") ? "BLANK" : null

  # The ruleset and the seeded file need a default branch to exist.
  auto_init = true

  archive_on_destroy = true

  # A personal account can only have these on public repos.
  dynamic "security_and_analysis" {
    for_each = local.public ? [1] : []

    content {
      secret_scanning {
        status = "enabled"
      }
      secret_scanning_push_protection {
        status = "enabled"
      }
    }
  }

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [auto_init] # only has an effect at creation
  }
}

resource "github_repository_vulnerability_alerts" "this" {
  repository = github_repository.this.name
  enabled    = true
}

resource "github_repository_dependabot_security_updates" "this" {
  repository = github_repository.this.name
  enabled    = true

  # GitHub refuses security updates while alerts are off.
  depends_on = [github_repository_vulnerability_alerts.this]
}

resource "github_workflow_repository_permissions" "this" {
  repository                   = github_repository.this.name
  default_workflow_permissions = "read"

  # Also lets workflows create pull requests, which release-please needs. GitHub
  # has one switch for both.
  can_approve_pull_request_reviews = true
}

resource "github_issue_label" "this" {
  for_each = var.labels

  repository  = github_repository.this.name
  name        = each.key
  color       = each.value.color
  description = each.value.description
}

moved {
  from = github_issue_label.security
  to   = github_issue_label.this
}

resource "github_repository_file" "dependabot" {
  count = var.seed_files ? 1 : 0

  repository     = github_repository.this.name
  file           = ".github/dependabot.yml"
  content        = file("${path.module}/artifacts/dependabot.yml")
  commit_message = "ci: add Dependabot updates for GitHub Actions"

  lifecycle {
    ignore_changes = all # from here on the file is edited by pull request
  }
}

resource "github_repository_file" "claude" {
  count = var.seed_files ? 1 : 0

  repository     = github_repository.this.name
  file           = "CLAUDE.md"
  content        = file("${path.module}/artifacts/new-repo-CLAUDE.md")
  commit_message = "docs: add CLAUDE.md"

  lifecycle {
    ignore_changes = all
  }

  # Two commits to one branch at the same time can conflict.
  depends_on = [github_repository_file.dependabot]
}

resource "github_repository_file" "required" {
  count = var.seed_files ? 1 : 0

  repository     = github_repository.this.name
  file           = ".github/workflows/required.yml"
  content        = file("${path.module}/artifacts/required.yml")
  commit_message = "ci: require conventional pull request titles"

  lifecycle {
    ignore_changes = all # from here on the file is edited by pull request
  }

  depends_on = [github_repository_file.dependabot, github_repository_file.claude]
}

resource "github_repository_file" "security_policy" {
  count = var.security_policy ? 1 : 0

  repository     = github_repository.this.name
  file           = "SECURITY.md"
  content        = file("${path.module}/artifacts/SECURITY.md")
  commit_message = "docs: add security policy"

  lifecycle {
    ignore_changes = all # from here on the file is edited by pull request
  }

  depends_on = [
    github_repository_file.dependabot,
    github_repository_file.claude,
    github_repository_file.required,
  ]
}

resource "github_repository_ruleset" "main" {
  repository  = github_repository.this.name
  name        = "main"
  target      = "branch"
  enforcement = "active"

  conditions {
    ref_name {
      include = ["~DEFAULT_BRANCH"]
      exclude = []
    }
  }

  dynamic "bypass_actors" {
    for_each = var.admin_bypass ? [1] : []

    content {
      actor_type  = "RepositoryRole"
      actor_id    = local.admin_role_id
      bypass_mode = "pull_request"
    }
  }

  rules {
    deletion         = true
    non_fast_forward = true

    # No approvals: with a single maintainer nobody else could give one.
    pull_request {
      required_approving_review_count = 0
      allowed_merge_methods           = var.allowed_merge_methods
    }

    # Review each pull request once, when it is ready for review.
    copilot_code_review {
      review_on_push             = false
      review_draft_pull_requests = false
    }

    dynamic "required_status_checks" {
      for_each = length(local.required_checks) > 0 ? [1] : []

      content {
        strict_required_status_checks_policy = var.require_up_to_date

        dynamic "required_check" {
          for_each = local.required_checks

          content {
            context        = required_check.value
            integration_id = local.github_actions_app_id
          }
        }
      }
    }
  }

  # The files are committed straight to the default branch, which this blocks.
  depends_on = [
    github_repository_file.dependabot,
    github_repository_file.claude,
    github_repository_file.required,
    github_repository_file.security_policy,
  ]
}

# The GitHub provider has no resource for the settings below.

# Lets anyone report a vulnerability without making it public. GitHub only has
# this for public repos. PUT turns it on and DELETE turns it off.
resource "restful_resource" "private_vulnerability_reporting" {
  count = local.public ? 1 : 0

  path          = "/repos/${github_repository.this.full_name}/private-vulnerability-reporting"
  create_method = "PUT"

  # PUT takes no body. This is what GET returns, so that Terraform notices when
  # the setting is turned off on GitHub.
  body = {
    enabled = true
  }
}

# These two APIs do not support DELETE, so destroying them patches the setting
# back to its default.

resource "restful_resource" "copilot_review" {
  path          = "/repos/${github_repository.this.full_name}/copilot/code-review/settings"
  create_method = "PATCH"
  update_method = "PATCH"
  delete_method = "PATCH"

  body = {
    review_effort = "lite"
  }
  delete_body = {
    review_effort = "inherit"
  }

  # The API takes a string but returns {configured, effective}. An unset effort
  # reads as "", which differs from the body and so gets corrected.
  read_response_template = "{\"review_effort\": \"$(body.review_effort.configured)\"}"
}

resource "restful_resource" "codeql" {
  count = local.public && var.codeql ? 1 : 0

  path          = "/repos/${github_repository.this.full_name}/code-scanning/default-setup"
  create_method = "PATCH"
  update_method = "PATCH"
  delete_method = "PATCH"

  body = {
    state = "configured"
  }
  delete_body = {
    state = "not-configured"
  }

  output_attrs = ["state"]

  # Setup runs in the background. The status code says nothing about whether it
  # has finished, so wait for the state itself.
  poll_create = {
    status_locator = "body.state"
    status = {
      success = "configured"
      pending = ["not-configured"]
    }
  }
  poll_update = {
    status_locator = "body.state"
    status = {
      success = "configured"
      pending = ["not-configured"]
    }
  }
}
