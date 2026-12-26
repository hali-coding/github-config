# The rest of the settings are in backend.hcl: run mise run init.
terraform {
  backend "s3" {
    key = "github-config/terraform.tfstate"
  }
}
