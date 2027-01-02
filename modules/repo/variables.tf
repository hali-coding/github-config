variable "name" {
  type = string
}

variable "visibility" {
  description = "public or private. Has no default, so a forgotten value cannot expose a repo."
  type        = string

  validation {
    condition     = contains(["public", "private"], var.visibility)
    error_message = "visibility must be public or private."
  }
}

variable "description" {
  type = string
}

variable "homepage" {
  type    = string
  default = ""
}

variable "topics" {
  type    = set(string)
  default = []
}

variable "labels" {
  description = "Labels to manage, by name. Others are left alone."
  type = map(object({
    color       = string
    description = string
  }))
  default = {}
}

variable "required_checks" {
  description = "Names of more GitHub Actions jobs that must pass before a pull request can merge, besides the check on its title."
  type        = set(string)
  default     = []
}

variable "require_pr_title" {
  description = "Require a Conventional Commits pull request title. The repo needs .github/workflows/required.yml, or nothing can merge."
  type        = bool
  default     = true
}

variable "require_up_to_date" {
  description = "Require a branch to contain the latest default branch before merging."
  type        = bool
  default     = false
}

variable "allowed_merge_methods" {
  description = "Ways to merge a pull request: merge, squash and rebase. Rebase keeps the branch's own commit messages, which nothing checks."
  type        = set(string)
  default     = ["squash"]

  validation {
    condition     = length(var.allowed_merge_methods) > 0 && length(setsubtract(var.allowed_merge_methods, ["merge", "squash", "rebase"])) == 0
    error_message = "allowed_merge_methods must have at least one of merge, squash and rebase, and nothing else."
  }
}

variable "admin_bypass" {
  description = "Let admins merge a pull request that breaks the rules, such as one with a failed check. They still cannot push directly."
  type        = bool
  default     = false
}

variable "codeql" {
  description = "Turn on CodeQL default setup. Ignored for private repos. Keep it false until a new repo contains code CodeQL can analyse."
  type        = bool
  default     = true
}

variable "security_policy" {
  description = "Commit SECURITY.md when the repo is created. Only for the .github repo, whose copy GitHub shows for every repo without its own. Do not change it afterwards, for the same reason as seed_files."
  type        = bool
  default     = false
}

variable "seed_files" {
  description = "Commit a starter .github/dependabot.yml, .github/workflows/required.yml and CLAUDE.md when the repo is created. Do not change it afterwards: both ways need a commit to the default branch, which the ruleset rejects."
  type        = bool
  default     = true
}
