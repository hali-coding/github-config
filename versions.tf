terraform {
  required_version = "~> 1.17"

  required_providers {
    github = {
      source  = "integrations/github"
      version = "~> 6.13"
    }
    # For the settings the GitHub provider has no resource for.
    restful = {
      source  = "magodo/restful"
      version = "~> 0.26.0"
    }
  }
}
