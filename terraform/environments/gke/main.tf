# GKE reference (environments/reference/staging): the testbed's staging root,
# built from the testbed's modules in the sibling checkout (../dep-dlm-testbed
# at the promoted tag; testbed_ref in CI). Own VPC and dep-dlm-reference-*
# names, so it runs beside the testbed's staging in the same project.

terraform {
  required_version = ">= 1.7"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
    http = {
      source  = "hashicorp/http"
      version = "~> 3.4"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

locals {
  name_prefix = "dep-dlm-${var.environment}"
  zone        = "${var.region}-b"
  testbed     = abspath("${path.root}/../../../../dep-dlm-testbed")
}

# Own VPC, subnet, secondary ranges and private services access: a second
# GKE cluster cannot share the testbed's staging ranges.
module "networking" {
  source = "../../../../dep-dlm-testbed/deploy/terraform/modules/networking"

  project_id  = var.project_id
  region      = var.region
  name_prefix = local.name_prefix
}

module "kubernetes" {
  source = "../../../../dep-dlm-testbed/deploy/terraform/modules/kubernetes"

  project_id          = var.project_id
  zone                = local.zone
  name_prefix         = local.name_prefix
  network_id          = module.networking.network_id
  subnet_id           = module.networking.subnet_id
  pods_range_name     = module.networking.pods_range_name
  services_range_name = module.networking.services_range_name
  deletion_protection = var.deletion_protection
}

module "rucio_database" {
  source = "../../../../dep-dlm-testbed/deploy/terraform/modules/database-postgres"

  project_id          = var.project_id
  region              = var.region
  name_prefix         = local.name_prefix
  network_id          = module.networking.network_id
  deletion_protection = var.deletion_protection
  availability_type   = "ZONAL"
}

module "fts_database" {
  source = "../../../../dep-dlm-testbed/deploy/terraform/modules/database-mysql"

  project_id          = var.project_id
  region              = var.region
  name_prefix         = local.name_prefix
  network_id          = module.networking.network_id
  deletion_protection = var.deletion_protection
  availability_type   = "ZONAL"
}

module "secrets" {
  source = "../../../../dep-dlm-testbed/deploy/terraform/modules/secrets"

  project_id                = var.project_id
  name_prefix               = local.name_prefix
  eso_service_account_email = module.kubernetes.eso_service_account_email

  rucio_db_host     = module.rucio_database.private_ip_address
  rucio_db_password = module.rucio_database.rucio_db_password
  fts_db_host       = module.fts_database.private_ip_address
  fts_db_password   = module.fts_database.fts_db_password

  bootstrap_userpass_pwd = var.bootstrap_userpass_pwd
  userpass_password      = var.userpass_password
  oidc_issuer            = var.oidc_issuer
  oidc_client_id         = var.oidc_client_id
  oidc_client_secret     = var.oidc_client_secret
  oidc_expected_scope    = var.oidc_expected_scope
  token_mode             = var.token_mode
  storage_ip             = module.validation_storage.external_ip

  rucio_host                   = "http://${module.kubernetes.rucio_public_hostname}"
  scope_profile                = var.scope_profile
  oidc_expected_audience       = var.oidc_expected_audience
  reporter_rucio_client_secret = var.reporter_rucio_client_secret
  reporter_rucio               = var.reporter_rucio
}

resource "google_dns_managed_zone" "internal" {
  name       = "${local.name_prefix}-internal"
  dns_name   = "${local.name_prefix}.example.com."
  visibility = "private"
  private_visibility_config {
    networks { network_url = module.networking.network_id }
  }
}

module "validation_storage" {
  source = "../../../../dep-dlm-testbed/deploy/terraform/modules/validation-storage"

  project_id            = var.project_id
  region                = var.region
  zone                  = local.zone
  network_id            = module.networking.network_id
  subnet_id             = module.networking.subnet_id
  name_prefix           = local.name_prefix
  terraform_ci_sa_email = "dep-dlm-terraform-ci@${var.project_id}.iam.gserviceaccount.com"

  hostname        = "valstorage.${local.name_prefix}.example.com"
  certs_secret_id = module.secrets.secret_ids["certs"]

  oidc_issuer       = var.oidc_issuer
  oidc_issuer_name  = var.oidc_issuer_name
  teapot_idp_name   = var.teapot_idp_name
  teapot_audiences  = var.teapot_audiences
  teapot_extra_subs = var.teapot_extra_subs

  repo_root = local.testbed

  labels = {
    environment = var.environment
    component   = "validation-storage"
  }

  dns_zone_name = google_dns_managed_zone.internal.name
}
