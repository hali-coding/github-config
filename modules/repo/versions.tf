terraform {
  required_version = "~> 1.17"

  required_providers {
    github = {
      source  = "integrations/github"
      version = "~> 6.13"
    }
    restful = {
      source  = "magodo/restful"
      version = "~> 0.26.0"
    }
  }
}
