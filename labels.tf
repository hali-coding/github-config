# The labels every repo has. Other labels, such as the ones Dependabot and
# release-please add, are left alone.
#
# default = true: GitHub adds the label to a new repo by itself.

locals {
  labels = {
    # Severity levels of GitHub's security advisories, for normal issues.
    "security:critical" = { color = "B60205", description = "Critical severity security issue" }
    "security:high"     = { color = "D93F0B", description = "High severity security issue" }
    "security:medium"   = { color = "FBCA04", description = "Medium severity security issue" }
    "security:low"      = { color = "0E8A16", description = "Low severity security issue" }

    # Kind of work. The colours and descriptions of the defaults are GitHub's own.
    "accessibility"   = { color = "f143ab", description = "Barrier affecting people with disabilities", default = true }
    "breaking change" = { color = "e11d21", description = "Existing users have to change something" }
    "bug"             = { color = "d73a4a", description = "Something isn't working", default = true }
    "chore"           = { color = "c5def5", description = "Maintenance that users do not notice" }
    "ci"              = { color = "bfdadc", description = "Workflows and builds" }
    "dependencies"    = { color = "0366d6", description = "Pull requests that update a dependency file" }
    "documentation"   = { color = "0075ca", description = "Improvements or additions to documentation", default = true }
    "enhancement"     = { color = "a2eeef", description = "New feature or request", default = true }
    "performance"     = { color = "5319e7", description = "Speed or resource use" }
    "refactor"        = { color = "d4c5f9", description = "Code change that keeps the behaviour the same" }
    "testing"         = { color = "bfd4f2", description = "Adding or fixing tests" }

    # State of an issue.
    "blocked"          = { color = "b60205", description = "Waiting for something else" }
    "duplicate"        = { color = "cfd3d7", description = "This issue or pull request already exists", default = true }
    "good first issue" = { color = "7057ff", description = "Good for newcomers", default = true }
    "help wanted"      = { color = "008672", description = "Extra attention is needed", default = true }
    "invalid"          = { color = "e4e669", description = "This doesn't seem right", default = true }
    "needs info"       = { color = "fef2c0", description = "Waiting for more information from the reporter" }
    "question"         = { color = "d876e3", description = "Further information is requested", default = true }
    "wontfix"          = { color = "ffffff", description = "This will not be worked on", default = true }
  }

  # The names of the labels each repo has now, or null for a repo that does not
  # exist yet.
  current_labels = {
    for repo, labels in data.restful_resource.labels :
    repo => labels.output == null ? null : [for label in labels.output : label.name]
  }

  # Creating a label that already exists fails. A new repo gets GitHub's default
  # labels as it is created, so those are left out until the next plan, which
  # finds and imports them.
  managed_labels = {
    for repo, current in local.current_labels :
    repo => { for name, label in local.labels : name => label if current != null || !try(label.default, false) }
  }

  label_imports = merge([
    for repo, current in local.current_labels : {
      for name in setintersection(keys(local.labels), coalesce(current, [])) :
      "${repo}:${name}" => { repo = repo, name = name }
    }
  ]...)
}

data "restful_resource" "labels" {
  for_each = local.repos

  id              = "/repos/hali-coding/${each.key}/labels"
  query           = { per_page = ["100"] }
  allow_not_exist = true
}

# Does nothing for labels that are already in state.
import {
  for_each = local.label_imports

  to = module.repo[each.value.repo].github_issue_label.this[each.value.name]
  id = each.key
}
