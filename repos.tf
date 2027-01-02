# Every repo managed here. To add one, add an entry: see README.md.
#
# Required: visibility, description.
# Optional: homepage, topics, required_checks, require_up_to_date, admin_bypass,
#           codeql, security_policy, seed_files (described in modules/repo/variables.tf).

locals {
  repos = {
    # GitHub shows the SECURITY.md in here for every repo without its own.
    ".github" = {
      visibility      = "public"
      description     = "Default community health files for my repos, such as the security policy"
      codeql          = false # nothing here that CodeQL can analyse
      security_policy = true
      seed_files      = false
    }

    beanweb = {
      visibility  = "public"
      description = "Represents a repository for the beanweb desktop environment - a simple BeOS-style web ui"
      homepage    = "https://beanweb.halicode.com/"
      topics      = ["beos", "desktop", "haiku", "vite", "webos"]
      seed_files  = false
    }

    beetrootbb = {
      visibility  = "private"
      description = "A repository for the phpBB3 migration compatible board written in Typescript."
      topics      = ["noghod", "phpbb", "phpbb-extension", "phpbb3", "typescript", "vite"]
      seed_files  = false
    }

    ghod = {
      visibility      = "public"
      description     = "ghod (GitHub Open Dash): a dashboard for open pull requests, security findings, open issues and failed workflows"
      homepage        = "https://ghod.halicode.com"
      topics          = ["code-scanning", "dashboard", "devops", "github", "github-api"]
      required_checks = ["App / Build and test", "Workflows / Workflow lint"] # from pr-checks.yml
    }

    # This repo.
    github-config = {
      visibility         = "public"
      description        = "Terraform for the settings of my GitHub repos"
      topics             = ["github", "terraform"]
      required_checks    = ["Plan / Terraform plan"] # from .github/workflows/plan.yml
      require_up_to_date = true                      # so the plan is for the code that gets merged
      admin_bypass       = true
      codeql             = false # nothing here that CodeQL can analyse
      seed_files         = false
    }

    github-workflows = {
      visibility  = "public"
      description = "Reusable GitHub Actions workflows for my repos"
      topics      = ["ci", "github-actions", "mise", "reusable-workflows"]
    }

    megadriveinvaders = {
      visibility  = "public"
      description = "Represents a repository for a homebrew SNES (Famicom) space shooter game"
      topics      = ["homebrew", "pvsneslib", "snes"]
      seed_files  = false
    }

    notonmytoe = {
      visibility  = "private"
      description = "The not on my toe game"
      homepage    = "https://notonmytoe.com/"
      topics      = ["a11y", "docker", "nginx", "python", "typescript", "uvicorn"]
      seed_files  = false
    }

    pbput = {
      visibility  = "public"
      description = "A file manager with phpBB3 integration - phpBB Put. Pronounced P B Put"
      topics      = ["file-manager", "file-upload", "php", "phpb", "phpbb", "noghod"]
      seed_files  = false
    }

    poochadventures = {
      visibility      = "public"
      description     = "Represents a repository for a small 3D world game built using Babylon.js"
      homepage        = "https://pooch.halicode.com"
      topics          = ["babylonjs", "babylonjs-game", "game", "typescript", "vite"]
      required_checks = ["Game / Build and test", "Workflows / Workflow lint"]
      seed_files      = false
    }

    rustfs-infra = {
      visibility  = "private"
      description = "Deployment code and runbook for RustFS object storage with site replication"
      topics      = ["object-storage", "rustfs", "s3", "self-hosted"]
    }

    ssltui = {
      visibility  = "public"
      description = "A local certificate authority TUI and Flask API service for local dev / homelab SSL management"
      topics      = ["certificate", "certificate-authority", "k8s", "ssl", "tls", "tui"]
      seed_files  = false
    }

    terraform-provider-proxmox = {
      visibility  = "public"
      description = "Terraform provider plugin for proxmox"
      seed_files  = false
      topics      = ["noghod"]

      # Has no required.yml.
      require_pr_title = false
    }

    waterpump = {
      visibility  = "public"
      description = "Represents a manger for the Linux LXD container tool with it's own cluster support with purpose of running dev testing workloads and scheduled tasks"
      topics      = ["container", "incus", "lxc", "python", "vite"]
      seed_files  = false
    }

    westcliffvillage = {
      visibility  = "private"
      description = "Website about the Westcliff area in Essex, UK"
      homepage    = "https://www.westcliffvillage.co.uk"
      topics      = ["essex", "nginx", "static-site", "website"]
    }
  }
}
