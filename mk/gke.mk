# GKE reference (terraform/environments/gke, environments/reference/staging):
# the testbed's staging root beside the testbed's own staging, same project.
# Included from the Makefile after mk/terraform.mk; TF_ENV=gke uses its tf-* targets.

GKE                 = terraform -chdir=terraform/environments/gke
GKE_KUBECONFIG      = $(KUBE_DIR)/config-gke
GKE_VALSTORAGE_HOST ?= valstorage.dep-dlm-reference.example.com

# The testbed's E2E reads the GKE root's outputs like its own staging root.
GKE_E2E = $(call testbed_e2e,staging,terraform/environments/gke)

.PHONY: gke-certs
gke-certs: ## Testbed certs for the GKE reference (validation storage SAN: its hostname)
	VALSTORAGE_EXTERNAL_SAN=$(GKE_VALSTORAGE_HOST) $(MAKE) -C $(TESTBED) certs

.PHONY: gke-init
gke-init: ## Init the GKE root and link the testbed certs into the downloaded secrets module
	$(MAKE) tf-init TF_ENV=gke
	@# modules/secrets reads ../../../../certs of its own copy, where generated certs are missing
	rm -rf terraform/environments/gke/.terraform/modules/secrets/certs
	ln -s $(abspath $(CERTS_DIR)) terraform/environments/gke/.terraform/modules/secrets/certs

.PHONY: gke-kubeconfig
gke-kubeconfig: ## Fetch the GKE reference's kubeconfig (.kube/config-gke)
	@mkdir -p $(KUBE_DIR)
	KUBECONFIG=$(GKE_KUBECONFIG) gcloud container clusters get-credentials \
	  "$$($(GKE) output -raw cluster_name)" --location "$$($(GKE) output -raw cluster_location)" \
	  --project "$$($(GKE) output -raw project_id)"

.PHONY: gke-e2e
gke-e2e: ## Run the testbed's E2E (init, transfers, deletion) against the GKE reference (OIDC_CLIENT_SECRET)
	@[ -n "$(OIDC_CLIENT_SECRET)" ] || { echo "ERROR: OIDC_CLIENT_SECRET must be set" >&2; exit 1; }
	mkdir -p $(TESTBED)/.kube
	cp $(GKE_KUBECONFIG) $(TESTBED)/.kube/config-staging
	export KUBECONFIG=$(GKE_KUBECONFIG); $(USERPASS_CFG_CMD); $(call e2e_steps,$(GKE_E2E))
