# On-premise reference (terraform/environments/onprem, environments/reference-onprem/staging):
# one kubeadm node with PostgreSQL, MySQL and Vault on the host, reached through IAP.
# Included from the Makefile after mk/terraform.mk.

VAULT_SAN       := $(or $(VAULT_SAN),10.40.0.10)
VALSTORAGE_HOST ?= valstorage.dep-dlm-onprem.example.com
ONPREM_KUBECONFIG = $(KUBE_DIR)/config-onprem

# Node coordinates from the infra root's outputs.
INFRA     = terraform -chdir=terraform/environments/onprem/infra
NODE_ARGS = "$$($(INFRA) output -raw node_name)" "$$($(INFRA) output -raw zone)" "$$($(INFRA) output -raw project_id)"
TUNNEL    = terraform/scripts/with-iap-tunnel.sh $(NODE_ARGS)

ONPREM_E2E = $(call testbed_e2e,onprem,terraform/environments/onprem/infra)

# With observability.collector: alloy, also the testbed's test_observability.py
# against the node's backend, after the transfers (it checks a rule metric).
# The test runs in a local container, which can't reach the node IP: Prometheus
# and Loki come through IAP tunnels on localhost. OBS_ENV on the command line
# overrides the testbed's GMP choice for GITOPS_ENV=staging.
ONPREM_ENV_FILE := environments/reference-onprem/staging/env.yaml
ifeq ($(shell yq '.observability.collector // ""' $(ONPREM_ENV_FILE)),alloy)
ONPREM_OBS_TEST = $(TUNNEL) 9090 19090 -- $(TUNNEL) 3100 13100 -- \
  $(ONPREM_E2E) test-observability OBS_ENV="PROMETHEUS_URL=http://127.0.0.1:19090 LOKI_URL=http://127.0.0.1:13100"
ONPREM_OBS_STEP = ; $(ONPREM_OBS_TEST)
endif

.PHONY: onprem-kubeconfig
onprem-kubeconfig: ## Fetch the node's kubeconfig (.kube/config-onprem) and cluster CA via IAP
	terraform/scripts/fetch-kubeconfig.sh $(NODE_ARGS) $(KUBE_DIR)

.PHONY: onprem-tunnel
onprem-tunnel: ## Keep an IAP tunnel to kube-apiserver open on localhost:16443 (Ctrl-C to stop)
	@echo "export KUBECONFIG=$(ONPREM_KUBECONFIG)"
	$(TUNNEL) 6443 16443 -- sleep infinity

.PHONY: onprem-certs
onprem-certs: ## Testbed certs (validation storage SAN: its hostname) and Vault's certificate
	VALSTORAGE_EXTERNAL_SAN=$(VALSTORAGE_HOST) $(MAKE) -C $(TESTBED) certs
	$(MAKE) onprem-vault-cert

.PHONY: onprem-vault-cert
onprem-vault-cert: ## Issue Vault's server certificate from the testbed CA (SAN: node IP, localhost for the tunnel)
	@[ -s "$(CERTS_DIR)/rucio_ca.key.pem" ] || { echo "ERROR: no CA key in $(CERTS_DIR)" >&2; exit 1; }
	ext=$$(mktemp); csr=$$(mktemp); \
	printf 'subjectAltName=IP:%s,IP:127.0.0.1,DNS:localhost\nbasicConstraints=CA:FALSE\nkeyUsage=critical,digitalSignature,keyEncipherment\nextendedKeyUsage=serverAuth\n' '$(VAULT_SAN)' > $$ext; \
	openssl req -new -newkey rsa:2048 -nodes -subj /CN=vault \
	  -keyout "$(CERTS_DIR)/vaultkey.pem" -out $$csr && \
	openssl x509 -req -in $$csr -CA "$(CERTS_DIR)/rucio_ca.pem" -CAkey "$(CERTS_DIR)/rucio_ca.key.pem" \
	  -set_serial 0x$$(openssl rand -hex 16) -days 365 -sha256 -extfile $$ext \
	  -out "$(CERTS_DIR)/vaultcert.pem"; \
	rc=$$?; rm -f $$ext $$csr; exit $$rc
	openssl verify -CAfile "$(CERTS_DIR)/rucio_ca.pem" "$(CERTS_DIR)/vaultcert.pem"

.PHONY: onprem-vault-init
onprem-vault-init: ## Initialise and unseal Vault on the node (once; init response -> Secret Manager)
	$(TUNNEL) 8200 18200 -- \
	  terraform/scripts/vault-init.sh "$$($(INFRA) output -raw vault_init_secret_id)" "$(abspath $(CERTS_DIR))/rucio_ca.pem"

.PHONY: onprem-vault-apply
onprem-vault-apply: ## Apply the vault root through an IAP tunnel (SCOPE_PROFILE, OIDC_CLIENT_SECRET)
	@[ -n "$(OIDC_CLIENT_SECRET)" ] || { echo "ERROR: OIDC_CLIENT_SECRET must be set" >&2; exit 1; }
	@$(TF_RESOLVE); \
	SECRET="$$($(INFRA) output -raw vault_init_secret_id)"; \
	export VAULT_TOKEN="$$(gcloud secrets versions access latest --secret "$${SECRET##*/}" --project "$$GCP_PROJECT_ID" | jq -r .root_token)"; \
	$(TF_VARS) $(TUNNEL) 8200 18200 -- \
	  terraform -chdir=terraform/environments/onprem/vault apply $(TF_APPROVE)

.PHONY: onprem-smoke-test
onprem-smoke-test: ## Smoke-test the node from pods (databases, Vault, observability backend, validation storage)
	$(TUNNEL) 6443 16443 -- \
	  env KUBECONFIG=$(ONPREM_KUBECONFIG) pytest terraform/tests/test_deployed_infra.py -v

.PHONY: onprem-e2e
onprem-e2e: ## Run the testbed's E2E (init, transfers, deletion; observability with collector alloy) against the on-premise reference (OIDC_CLIENT_SECRET)
	@[ -n "$(OIDC_CLIENT_SECRET)" ] || { echo "ERROR: OIDC_CLIENT_SECRET must be set" >&2; exit 1; }
	mkdir -p $(TESTBED)/.kube
	cp $(ONPREM_KUBECONFIG) $(TESTBED)/.kube/config-onprem
	$(TUNNEL) 6443 16443 -- env KUBECONFIG=$(ONPREM_KUBECONFIG) bash -ec '$(USERPASS_CFG_CMD); $(call e2e_steps,$(ONPREM_E2E))$(ONPREM_OBS_STEP)'

.PHONY: onprem-grafana
onprem-grafana: ## Open the node's Grafana through IAP on http://localhost:3000 (Ctrl-C to stop)
	@echo "Grafana: http://localhost:3000 (admin/admin on first login, then change it)"
	$(TUNNEL) 3000 3000 -- sleep infinity

.PHONY: onprem-test-observability
onprem-test-observability: ## Only the testbed's test_observability.py against the node's backend (after transfers)
	$(TUNNEL) 6443 16443 -- env KUBECONFIG=$(ONPREM_KUBECONFIG) bash -ec '$(ONPREM_OBS_TEST)'
