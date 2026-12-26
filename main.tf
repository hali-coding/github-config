module "repo" {
  source   = "./modules/repo"
  for_each = local.repos

  name            = each.key
  visibility      = each.value.visibility
  description     = each.value.description
  homepage        = try(each.value.homepage, "")
  topics          = try(each.value.topics, [])
  required_checks = try(each.value.required_checks, [])
  codeql          = try(each.value.codeql, true)
  seed_files      = try(each.value.seed_files, true)
}
