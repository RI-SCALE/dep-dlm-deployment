# Shared inputs: testbed checkout, IdP profile, usage reporter client, E2E.
# Included first from the Makefile.

TESTBED        ?= ../dep-dlm-testbed
CERTS_DIR      ?= $(TESTBED)/certs
KUBE_DIR       := $(CURDIR)/.kube
E2E_NAMESPACE  ?= dep-dlm-staging

# OIDC inputs per IdP profile (same values as the testbed's mk/config.mk).
# $(or …): set-but-empty variables (e.g. from a sourced env file) fall back to the defaults.
SCOPE_PROFILE          := $(or $(SCOPE_PROFILE),egi-dev)
OIDC_CLIENT_SECRET     ?=
BOOTSTRAP_USERPASS_PWD ?= secret
USERPASS_PASSWORD      ?= secret
ifeq ($(SCOPE_PROFILE),egi-dev)
  TOKEN_MODE               := $(or $(TOKEN_MODE),unmanaged)
  OIDC_ISSUER_NAME         := $(or $(OIDC_ISSUER_NAME),egi-checkin-dev)
  OIDC_ISSUER              := $(or $(OIDC_ISSUER),https://aai-dev.egi.eu/auth/realms/egi)
  OIDC_TOKEN_URL           := $(or $(OIDC_TOKEN_URL),$(OIDC_ISSUER)/protocol/openid-connect/token)
  OIDC_CLIENT_ID           := $(or $(OIDC_CLIENT_ID),699e9e29-29e8-4220-8863-5306d8a7feb8)
  OIDC_EXPECTED_SCOPE      := $(or $(OIDC_EXPECTED_SCOPE),openid profile eduperson_entitlement offline_access read:/ write:/)
  TEAPOT_AUDIENCES         ?= []
  TEAPOT_EXTRA_SUBS        ?= ["0f842730-ebfb-4de6-bcbb-3a44aab5a467@egi.eu","aa886829a0a894933008498cfe62264d899422f55b408560a259311776f0e519@egi.eu"]
  OIDC_IDENTITY_SUB        ?= aa886829a0a894933008498cfe62264d899422f55b408560a259311776f0e519@egi.eu
  REPORTER_RUCIO_CLIENT_ID ?= ba1fca56-245f-4f5c-968b-6c73485f5011
  REPORTER_RUCIO_SCOPE     ?= openid profile eduperson_entitlement read:/ write:/
else ifeq ($(SCOPE_PROFILE),ls-aai-dev)
  TOKEN_MODE               := $(or $(TOKEN_MODE),managed)
  OIDC_ISSUER_NAME         := $(or $(OIDC_ISSUER_NAME),lsaai-dev)
  OIDC_ISSUER              := $(or $(OIDC_ISSUER),https://login.aai.lifescience-ri.eu/oidc/)
  OIDC_TOKEN_URL           := $(or $(OIDC_TOKEN_URL),https://login.aai.lifescience-ri.eu/oidc/token)
  OIDC_CLIENT_ID           := $(or $(OIDC_CLIENT_ID),4ff05c0b-1d83-42b7-a00a-8bd162df4165)
  OIDC_EXPECTED_SCOPE      := $(or $(OIDC_EXPECTED_SCOPE),openid profile eduperson_entitlement offline_access)
  TEAPOT_AUDIENCES         ?= ["https://teapot1.example.org/","https://teapot2.example.org/"]
  TEAPOT_EXTRA_SUBS        ?= ["4ff05c0b-1d83-42b7-a00a-8bd162df4165","28f7bc3a2d32a4a722f6eb24f77f7fbe42eb6471@lifescience-ri.eu"]
  OIDC_IDENTITY_SUB        ?= 28f7bc3a2d32a4a722f6eb24f77f7fbe42eb6471@lifescience-ri.eu
  REPORTER_RUCIO_CLIENT_ID ?= $(OIDC_CLIENT_ID)
  REPORTER_RUCIO_SCOPE     ?= $(OIDC_EXPECTED_SCOPE)
else
  $(error SCOPE_PROFILE must be egi-dev or ls-aai-dev, got '$(SCOPE_PROFILE)')
endif
ifeq ($(SCOPE_PROFILE)/$(TOKEN_MODE),egi-dev/managed)
  $(error egi-dev needs TOKEN_MODE=unmanaged (EGI dev rejects custom audiences))
endif
OIDC_IDENTITY_EMAIL ?= marvin.gajek@cern.ch

# Usage reporter's Rucio client; the secret falls back to the Rucio client's.
REPORTER_RUCIO_TOKEN_URL     ?= $(OIDC_TOKEN_URL)
REPORTER_RUCIO_RESOURCE      ?=
REPORTER_RUCIO_CLIENT_SECRET := $(or $(REPORTER_RUCIO_CLIENT_SECRET),$(OIDC_CLIENT_SECRET))

# --- E2E: the testbed's suite against a reference environment -----------------
# Smoke subset: one transfer per storage type and the rule deletion through the
# reaper (the full suite runs in the testbed; PYTEST_K= runs everything).
PYTEST_K ?= test_xrd3_to_xrd4 or test_teapot1_to_teapot2 or test_rule_deletion_via_judge_cleaner_and_reaper

# $(call testbed_e2e,<testbed TF_ENV>,<infra root dir>): the testbed's make, pointed at a root's outputs.
testbed_e2e = $(MAKE) -C $(TESTBED) GITOPS_ENV=staging TF_ENV=$(1) \
	TF_DIR=$(abspath $(2)) K8S_NAMESPACE=$(E2E_NAMESPACE) \
	SCOPE_PROFILE=$(SCOPE_PROFILE) TOKEN_MODE=$(TOKEN_MODE) DAEMON_MODE=daemons \
	OIDC_GRANT_TYPE=client_credentials OIDC_TOKEN_URL=$(OIDC_TOKEN_URL) \
	OIDC_ISSUER=$(OIDC_ISSUER) OIDC_CLIENT_ID=$(OIDC_CLIENT_ID) \
	OIDC_EXPECTED_SCOPE="$(OIDC_EXPECTED_SCOPE)" PYTEST_K="$(PYTEST_K)"

# $(call e2e_steps,<testbed make>): init, map the test identity, run the suites.
# No single quotes: onprem-e2e runs it inside bash -ec '…'.
e2e_steps = $(1) init; \
	kubectl -n $(E2E_NAMESPACE) exec deploy/rucio-server -c rucio-server -- \
	  rucio-admin identity add --type OIDC --id "SUB=$(OIDC_IDENTITY_SUB), ISS=$(OIDC_ISSUER)" \
	  --account randomaccount --email $(OIDC_IDENTITY_EMAIL) || true; \
	$(1) test-rucio-transfers test-rucio-deletion

# userpass-client.cfg for the testbed's E2E container, from the deployed secret.
USERPASS_CFG_CMD = kubectl -n $(E2E_NAMESPACE) get secret dep-dlm-config -o jsonpath="{.data.userpass-client\.cfg}" | base64 -d > $(TESTBED)/userpass-client.cfg
