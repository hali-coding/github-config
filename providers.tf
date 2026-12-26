variable "github_token" {
  description = "GitHub token with the repo scope. mise.toml sets it from the gh login."
  type        = string
  sensitive   = true
  ephemeral   = true # kept out of state and plan files
}

provider "github" {
  owner = "hali-coding"
  token = var.github_token
}

provider "restful" {
  base_url = "https://api.github.com"

  security = {
    http = {
      token = {
        token = var.github_token
      }
    }
  }

  header = {
    Accept               = "application/vnd.github+json"
    X-GitHub-Api-Version = "2026-03-10"
  }
}
