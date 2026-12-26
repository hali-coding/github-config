# Shared R2 settings, used as: terraform init -backend-config=backend.hcl
# The keys come from .env, see .env.example.
bucket    = "state"
region    = "auto"
endpoints = { s3 = "https://70c16ce8f180732b93f813302bc02569.r2.cloudflarestorage.com" }

use_lockfile   = true
use_path_style = true

# R2 is not AWS, so skip what only AWS supports.
skip_credentials_validation = true
skip_metadata_api_check     = true
skip_region_validation      = true
skip_requesting_account_id  = true
skip_s3_checksum            = true
