# Terraform roots under terraform/environments (TF_ENV=onprem/infra|onprem/vault|gke).
# Included from the Makefile after mk/config.mk.

TESTBED_ENV       ?= staging
TESTBED_BOOTSTRAP ?= $(TESTBED)/deploy/terraform/bootstrap
TF_RESOLVE         = eval "$$(TESTBED_BOOTSTRAP=$(TESTBED_BOOTSTRAP) terraform/scripts/resolve-tf-env.sh $(TESTBED_ENV))"

TF_ENV   ?= onprem/infra
TF_DIR    = terraform/environments/$(TF_ENV)
TERRAFORM = terraform -chdir=$(TF_DIR)

AUTO_APPROVE ?=
TF_APPROVE    = $(if $(filter 1,$(AUTO_APPROVE)),-auto-approve,)

TF_DOC_DIRS = terraform/environments/onprem/infra terraform/environments/onprem/vault \
              terraform/environments/gke \
              terraform/modules/networking terraform/modules/onprem-node terraform/modules/vault-config

# Every TF_VAR_* any root uses; Terraform ignores those a root doesn't declare.
# Expand in the same shell as $(TF_RESOLVE).
define TF_VARS
TF_VAR_project_id="$$GCP_PROJECT_ID" \
	TF_VAR_region="$$GCP_REGION" \
	TF_VAR_state_bucket="$$TF_STATE_BUCKET" \
	TF_VAR_certs_dir="$(abspath $(CERTS_DIR))" \
	TF_VAR_kubernetes_ca_cert_file="$(KUBE_DIR)/onprem-ca.crt" \
	TF_VAR_scope_profile="$(SCOPE_PROFILE)" \
	TF_VAR_token_mode="$(TOKEN_MODE)" \
	TF_VAR_oidc_issuer="$(OIDC_ISSUER)" \
	TF_VAR_oidc_issuer_name="$(OIDC_ISSUER_NAME)" \
	TF_VAR_oidc_client_id="$(OIDC_CLIENT_ID)" \
	TF_VAR_oidc_client_secret="$(OIDC_CLIENT_SECRET)" \
	TF_VAR_oidc_expected_scope="$(OIDC_EXPECTED_SCOPE)" \
	TF_VAR_bootstrap_userpass_pwd="$(BOOTSTRAP_USERPASS_PWD)" \
	TF_VAR_userpass_password="$(USERPASS_PASSWORD)" \
	TF_VAR_teapot_audiences='$(TEAPOT_AUDIENCES)' \
	TF_VAR_teapot_extra_subs='$(TEAPOT_EXTRA_SUBS)' \
	TF_VAR_reporter_rucio_client_secret="$(REPORTER_RUCIO_CLIENT_SECRET)" \
	TF_VAR_reporter_rucio='{"token_url":"$(REPORTER_RUCIO_TOKEN_URL)","client_id":"$(REPORTER_RUCIO_CLIENT_ID)","scope":"$(REPORTER_RUCIO_SCOPE)","resource":"$(REPORTER_RUCIO_RESOURCE)"}'
endef

.PHONY: tf-fmt
tf-fmt: ## Format all Terraform files
	terraform fmt -recursive terraform

.PHONY: tf-init
tf-init: ## Init a Terraform root (TF_ENV=onprem/infra|onprem/vault|gke)
	@$(TF_RESOLVE); \
	$(TERRAFORM) init -backend-config="bucket=$$TF_STATE_BUCKET" -backend-config="prefix=$(TF_ENV)"

.PHONY: tf-validate
tf-validate: ## Validate TF_ENV (after tf-init)
	$(TERRAFORM) validate

.PHONY: tf-plan
tf-plan: ## Plan TF_ENV (CERTS_DIR=<testbed certs/>)
	@$(TF_RESOLVE); \
	$(TF_VARS) $(TERRAFORM) plan -out=tfplan

.PHONY: tf-apply
tf-apply: ## Apply TF_ENV (saved plan if present; AUTO_APPROVE=1 for CI)
	@if [ -f $(TF_DIR)/tfplan ]; then \
	  $(TERRAFORM) apply $(TF_APPROVE) tfplan && rm -f $(TF_DIR)/tfplan; \
	else \
	  $(TF_RESOLVE); $(TF_VARS) $(TERRAFORM) apply $(TF_APPROVE); \
	fi

.PHONY: tf-destroy
tf-destroy: ## Destroy TF_ENV
	@$(TF_RESOLVE); \
	$(TF_VARS) $(TERRAFORM) destroy $(TF_APPROVE)

.PHONY: tf-output
tf-output: ## Show TF_ENV's outputs
	$(TERRAFORM) output

.PHONY: tf-docs
tf-docs: ## Inject Terraform reference docs into each root's/module's README.md (needs terraform-docs)
	@command -v terraform-docs >/dev/null 2>&1 || { echo "terraform-docs not found (see .devcontainer/setup.sh)" >&2; exit 1; }
	@for dir in $(TF_DOC_DIRS); do \
	  echo "==> $$dir/README.md"; \
	  terraform-docs markdown table --sort-by required --output-file README.md --output-mode inject "$$dir"; \
	done

.PHONY: tf-import
tf-import: ## Import an existing cloud resource into TF_ENV's state: RESOURCE=<address> ID=<cloud id>
	@[ -n "$(RESOURCE)" ] && [ -n "$(ID)" ] || \
	  { echo "ERROR: usage: make tf-import RESOURCE=<terraform address> ID=<cloud resource id>"; exit 1; }
	@$(TF_RESOLVE); \
	$(TF_VARS) terraform -chdir=$(TF_DIR) import -no-color "$(RESOURCE)" "$(ID)"
