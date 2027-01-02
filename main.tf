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
  require_up_to_date    = try(each.value.require_up_to_date, false)
  admin_bypass          = try(each.value.admin_bypass, false)
  allowed_merge_methods = try(each.value.allowed_merge_methods, ["squash"])
  codeql                = try(each.value.codeql, true)
  security_policy       = try(each.value.security_policy, false)
  seed_files            = try(each.value.seed_files, true)
}
