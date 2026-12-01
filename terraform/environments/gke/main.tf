# GKE reference (environments/reference/staging): the testbed's staging root,
# built from the testbed's modules pinned by commit (as the on-premise root).
# Own VPC and dep-dlm-reference-* names, so it runs beside the testbed's
# staging in the same project. Bump the ref with each promoted testbed tag.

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
  # Terraform downloads the whole testbed repo for a //subdir source; the
  # validation storage module reads repo files from that copy (as onprem/infra).
  testbed = abspath("${path.root}/.terraform/modules/validation_storage")
}

# Own VPC, subnet, secondary ranges and private services access: a second
# GKE cluster cannot share the testbed's staging ranges.
module "networking" {
  source = "git::https://github.com/RI-SCALE/dep-dlm-testbed.git//deploy/terraform/modules/networking?ref=65d026189fb6c2475a44d751b03d54821e2dffa3"

  project_id  = var.project_id
  region      = var.region
  name_prefix = local.name_prefix
}

module "kubernetes" {
  source = "git::https://github.com/RI-SCALE/dep-dlm-testbed.git//deploy/terraform/modules/kubernetes?ref=65d026189fb6c2475a44d751b03d54821e2dffa3"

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
  source = "git::https://github.com/RI-SCALE/dep-dlm-testbed.git//deploy/terraform/modules/database-postgres?ref=65d026189fb6c2475a44d751b03d54821e2dffa3"

  project_id          = var.project_id
  region              = var.region
  name_prefix         = local.name_prefix
  network_id          = module.networking.network_id
  deletion_protection = var.deletion_protection
  availability_type   = "ZONAL"

  # Cloud SQL private IP needs the private services connection, which the
  # testbed creates in its bootstrap; here it is in the same apply.
  depends_on = [module.networking]
}

module "fts_database" {
  source = "git::https://github.com/RI-SCALE/dep-dlm-testbed.git//deploy/terraform/modules/database-mysql?ref=65d026189fb6c2475a44d751b03d54821e2dffa3"

  project_id          = var.project_id
  region              = var.region
  name_prefix         = local.name_prefix
  network_id          = module.networking.network_id
  deletion_protection = var.deletion_protection
  availability_type   = "ZONAL"

  depends_on = [module.networking]
}

module "secrets" {
  source = "git::https://github.com/RI-SCALE/dep-dlm-testbed.git//deploy/terraform/modules/secrets?ref=65d026189fb6c2475a44d751b03d54821e2dffa3"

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
  source = "git::https://github.com/RI-SCALE/dep-dlm-testbed.git//deploy/terraform/modules/validation-storage?ref=65d026189fb6c2475a44d751b03d54821e2dffa3"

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

# Fixed name for the Rucio database: values.yaml keeps it across recreates
resource "google_dns_record_set" "rucio_db" {
  project      = var.project_id
  managed_zone = google_dns_managed_zone.internal.name
  name         = "rucio-db.${local.name_prefix}.example.com."
  type         = "A"
  ttl          = 60
  rrdatas      = [module.rucio_database.private_ip_address] # same expression as the rucio_database_private_ip output
}
