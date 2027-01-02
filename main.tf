module "repo" {
  source   = "./modules/repo"
  for_each = local.repos

  name                  = each.key
  visibility            = each.value.visibility
  description           = each.value.description
  homepage              = try(each.value.homepage, "")
  topics                = try(each.value.topics, [])
  labels                = local.managed_labels[each.key]
  required_checks       = try(each.value.required_checks, [])
  require_pr_title      = try(each.value.require_pr_title, true)
  require_up_to_date    = try(each.value.require_up_to_date, false)
  admin_bypass          = try(each.value.admin_bypass, false)
  allowed_merge_methods = try(each.value.allowed_merge_methods, ["squash"])
  codeql                = try(each.value.codeql, true)
  security_policy       = try(each.value.security_policy, false)
  seed_files            = try(each.value.seed_files, true)
}

# These repos got their required.yml by pull request, after Terraform had created
# them. Without the import it would try to commit the file again, which the
# ruleset blocks. Does nothing once they are in state.
import {
  for_each = toset([
    for repo in ["ghod", "github-workflows", "rustfs-infra"] : repo
    if try(local.repos[repo].seed_files, true)
  ])

  to = module.repo[each.key].github_repository_file.required[0]
  id = "${each.key}:.github/workflows/required.yml:"
}
