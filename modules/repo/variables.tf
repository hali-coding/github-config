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

variable "required_checks" {
  description = "Names of the GitHub Actions jobs that must pass before a pull request can merge."
  type        = set(string)
  default     = []
}

variable "codeql" {
  description = "Turn on CodeQL default setup. Ignored for private repos. Keep it false until a new repo contains code CodeQL can analyse."
  type        = bool
  default     = true
}

variable "seed_files" {
  description = "Commit a starter .github/dependabot.yml and CLAUDE.md when the repo is created. Do not change it afterwards: both ways need a commit to the default branch, which the ruleset rejects."
  type        = bool
  default     = true
}
