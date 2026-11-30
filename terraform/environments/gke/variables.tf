variable "project_id" {
  description = "GCP project (testbed bootstrap output project_ids.staging)"
  type        = string
}

variable "region" {
  description = "GCP region (testbed bootstrap output regions.staging)"
  type        = string
}

variable "environment" {
  description = "Name prefix dep-dlm-<environment>; keeps resources apart from the testbed's staging"
  type        = string
  default     = "reference"
}

variable "deletion_protection" {
  description = "Off: the reference is torn down freely"
  type        = bool
  default     = false
}

variable "bootstrap_userpass_pwd" {
  description = "Bootstrap ddmlab userpass password ([client]/[bootstrap] in rucio.cfg)"
  type        = string
  sensitive   = true
}

variable "userpass_password" {
  description = "ddmlab password in userpass-client.cfg (E2E container)"
  type        = string
  sensitive   = true
}

variable "scope_profile" {
  description = "IdP profile: egi-dev or ls-aai-dev"
  type        = string
}

variable "token_mode" {
  description = "managed | unmanaged"
  type        = string
  default     = "managed"
  validation {
    condition     = contains(["managed", "unmanaged"], var.token_mode)
    error_message = "token_mode must be 'managed' or 'unmanaged'."
  }
}

variable "oidc_issuer" {
  description = "OIDC issuer URL"
  type        = string
}

variable "oidc_issuer_name" {
  description = "Short label for oidc_issuer (egi-checkin-dev, lsaai-dev)"
  type        = string
}

variable "oidc_client_id" {
  description = "Rucio/FTS OIDC client ID"
  type        = string
}

variable "oidc_client_secret" {
  description = "Rucio/FTS OIDC client secret"
  type        = string
  sensitive   = true
}

variable "oidc_expected_scope" {
  description = "Passed to module.secrets"
  type        = string
  default     = "openid offline_access storage.read:/ storage.modify:/"
}

variable "oidc_expected_audience" {
  description = "rucio.cfg [oidc] expected_audience"
  type        = string
  default     = "https://fts.example.org/"
}

variable "teapot_idp_name" {
  description = "IdP display name for Teapot's storage area"
  type        = string
  default     = "egi"
}

variable "teapot_audiences" {
  description = "Teapot audience restriction list (LS AAI only)"
  type        = list(string)
  default     = []
}

variable "teapot_extra_subs" {
  description = "Subs mapped to the local teapot user"
  type        = list(string)
  default     = []
}

variable "reporter_rucio_client_secret" {
  description = "Usage reporter's client_credentials secret"
  type        = string
  sensitive   = true
  default     = ""
}

variable "reporter_rucio" {
  description = "Usage reporter's Rucio OIDC client (non-secret)"
  type = object({
    token_url = string
    client_id = string
    scope     = string
    resource  = string
  })
  default = { token_url = "", client_id = "", scope = "", resource = "" }
}
