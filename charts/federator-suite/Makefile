# Federator Suite Helm Chart Makefile

.PHONY: help
help: ## Show this help message
	@echo "Federator Suite"
	@echo "==============="
	@echo ""
	@echo "Targets:"
	@grep -E '^[a-zA-Z0-9_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-30s\033[0m %s\n", $$1, $$2}'
	@echo ""
	@echo "Variables:"
	@echo "  ENV                  environment: local, dev, or prod (default: local)"
	@echo "  RELEASE_NAME         helm release name (default: federator-suite)"
	@echo "  NAMESPACE            kubernetes namespace (dev: helm-ia-federation, local/prod: ia-federation)"
	@echo "  VALUES_FILE          path to additional Helm values (required for dev/prod)"
	@echo "  SECRETS_FILE         path to Helm secrets values (required for dev/prod deploy)"
	@echo "  ORG                  organisation identifier for generate-certs (default: org1)"
	@echo "  TYPE                 image registry type for image_pull_secrets (default: aws)"
	@echo "  CREDS                registry credentials json for image_pull_secrets"
	@echo ""
	@echo "Examples:"
	@echo "  make deploy-local"
	@echo "  make validate"
	@echo "  make deploy ENV=dev VALUES_FILE=/path/to/values.yaml SECRETS_FILE=/path/to/secrets.yaml"

# ============================================
# Configuration
# ============================================

ENV ?= local
RELEASE_NAME ?= federator-suite
ORG ?= org1
CHART_PATH = .
MAKESCRIPTS = scripts/make
TYPE ?= aws
CREDS ?=

COMPONENT_VALUES = -f values/common-values.yaml -f values/kafka.yaml -f values/valkey.yaml -f values/vault.yaml -f values/certificate-manager.yaml -f values/secure-opa-agent.yaml -f values/federator.yaml -f values/istio.yaml

ifeq ($(ENV),local)
LOCAL_VALUES = -f values/local/local.yml
NAMESPACE ?= ia-federation
else ifeq ($(ENV),dev)
NAMESPACE ?= helm-ia-federation
else ifeq ($(ENV),prod)
NAMESPACE ?= ia-federation
else
$(error Unknown environment: $(ENV). Valid: local, dev, prod)
endif

VALUES_FILES = $(COMPONENT_VALUES) $(LOCAL_VALUES) \
	$(if $(strip $(VALUES_FILE)),-f "$(VALUES_FILE)") \
	$(if $(strip $(SECRETS_FILE)),-f "$(SECRETS_FILE)")

# ============================================
# Deploy
# ============================================

.PHONY: deploy
deploy: ## Deploy Federator Suite (ENV=local|dev|prod)
	@echo "==> Deploying to $(ENV) (NS=$(NAMESPACE))..."
	@$(MAKE) pre-deploy-check
	@$(MAKE) setup_cluster
	@$(MAKE) build_deps
	@$(MAKE) install_strimzio
	@$(MAKE) install_vault_secrets_operator
	@$(MAKE) _istio-inject-if-enabled
	@echo "==> Installing chart..."
ifeq ($(ENV),local)
	@helm upgrade --install $(RELEASE_NAME) $(CHART_PATH) -n $(NAMESPACE) $(VALUES_FILES) --timeout 10m
	@echo "==> Waiting for applications..."
	@kubectl rollout status -n $(NAMESPACE) deployment/$(RELEASE_NAME)-federator-server --timeout=10m
	@kubectl rollout status -n $(NAMESPACE) deployment/$(RELEASE_NAME)-federator-client --timeout=10m
else
	@helm upgrade --install $(RELEASE_NAME) $(CHART_PATH) -n $(NAMESPACE) $(VALUES_FILES) --wait --timeout 10m
endif
	@$(MAKE) _verify
	@echo "==> Deployment complete!"

.PHONY: deploy-local
deploy-local: ## Deploy to local Kind cluster
	@$(MAKE) deploy ENV=local

.PHONY: upgrade
upgrade: _check-values ## Fast Helm upgrade (for iterative dev)
	@echo "==> Upgrading $(RELEASE_NAME) in $(NAMESPACE) ($(ENV))..."
	@kubectl delete configmap federator-server-properties federator-client-properties -n $(NAMESPACE) 2>/dev/null || true
	@helm upgrade $(RELEASE_NAME) $(CHART_PATH) -n $(NAMESPACE) $(VALUES_FILES)
	@echo "==> Upgrade complete!"

# ============================================
# Internal Targets
# ============================================

.PHONY: setup_cluster
setup_cluster:
ifeq ($(ENV),local)
	@echo "==> Cluster setup (local)..."
	@if kind get clusters | grep -q federator-suite-kind-cluster; then \
echo "  Kind cluster exists"; \
else \
echo "  → Creating Kind cluster..."; \
kind create cluster --name federator-suite-kind-cluster --config kind-config.yaml; \
fi
	@kubectl config use-context kind-federator-suite-kind-cluster
	@kubectl create namespace $(NAMESPACE) --dry-run=client -o yaml | kubectl apply -f -
	@kubectl label namespace $(NAMESPACE) istio-injection=enabled --overwrite || true
else
	@echo "==> Verifying cluster..."
	@kubectl cluster-info > /dev/null
	@kubectl get namespace $(NAMESPACE) > /dev/null 2>&1 || (echo "ERROR: Namespace $(NAMESPACE) does not exist!" && exit 1)
	@echo "  Connected to $(ENV), namespace $(NAMESPACE) exists"
endif

.PHONY: build_deps
build_deps:
	@bash $(MAKESCRIPTS)/build_deps.sh

.PHONY: install_strimzio
install_strimzio: _check-values ## Install or verify the Strimzi prerequisite when bundled Kafka is enabled
	@# Only install Strimzi when the resolved chart creates bundled Kafka resources.
	@if helm template $(RELEASE_NAME) $(CHART_PATH) -n $(NAMESPACE) $(VALUES_FILES) 2>/dev/null | grep -q 'apiVersion: kafka.strimzi.io/v1'; then \
		bash $(MAKESCRIPTS)/install_strimzio.sh; \
	else \
		echo "==> External Kafka configured; skipping Strimzi installation"; \
	fi

.PHONY: install_vault_secrets_operator
install_vault_secrets_operator: ## Install or verify the Vault Secrets Operator prerequisite
	@bash $(MAKESCRIPTS)/install_vault_secrets_operator.sh

.PHONY: image_pull_secrets
image_pull_secrets: ## Create or refresh a registry image-pull Secret
	@bash $(MAKESCRIPTS)/image_pull_secrets.sh "$(NAMESPACE)" "$(TYPE)" '$(CREDS)'

.PHONY: _istio-inject-if-enabled
_istio-inject-if-enabled: _check-values
	@ISTIO_ENABLED=$$(helm template $(RELEASE_NAME) $(CHART_PATH) -n $(NAMESPACE) $(VALUES_FILES) 2>/dev/null | \
	grep -B2 "kind: Gateway" | grep -q "networking.istio.io" && echo "true" || echo "false"); \
	if [ "$$ISTIO_ENABLED" = "true" ]; then \
	kubectl label namespace $(NAMESPACE) istio-injection=enabled --overwrite 2>/dev/null || true; \
	echo "  Istio injection enabled"; \
	fi

.PHONY: _verify
_verify:
	@echo ""
	@echo "Pods:"
	@kubectl get pods -n $(NAMESPACE)
	@echo ""
	@echo "Services:"
	@kubectl get svc -n $(NAMESPACE)

# ============================================
# Validation & Testing
# ============================================

.PHONY: validate
validate: _check-values check-secrets ## Validate configuration before deployment
	@echo "==> Validating ($(ENV)/$(NAMESPACE))..."
	@helm lint $(CHART_PATH) $(VALUES_FILES)
	@echo "  Validation passed"

.PHONY: _check-values
_check-values:
ifneq ($(ENV),local)
	@test -n "$(VALUES_FILE)" || (echo "ERROR: Set VALUES_FILE for ENV=$(ENV)" >&2 && exit 1)
endif
	@if [ -n "$(VALUES_FILE)" ]; then test -f "$(VALUES_FILE)" || (echo "ERROR: $(VALUES_FILE) not found" >&2 && exit 1); fi
	@if [ -n "$(SECRETS_FILE)" ]; then test -f "$(SECRETS_FILE)" || (echo "ERROR: $(SECRETS_FILE) not found" >&2 && exit 1); fi

.PHONY: check-cluster
check-cluster: ## Check cluster connectivity
	@echo "==> Cluster check..."
ifeq ($(ENV),local)
	@if kubectl cluster-info 2>/dev/null | head -3; then \
		echo ""; \
		echo "Context: $$(kubectl config current-context 2>/dev/null || echo '(none)')"; \
		kubectl get namespace $(NAMESPACE) 2>/dev/null || echo "  ⚠ Namespace $(NAMESPACE) does not exist (will be created)"; \
	else \
		echo "  ⚠ No cluster found — will be created by setup_cluster"; \
	fi
else
	@kubectl cluster-info | head -3
	@echo ""
	@echo "Context: $$(kubectl config current-context)"
	@kubectl get namespace $(NAMESPACE) 2>/dev/null || echo "  ⚠ Namespace $(NAMESPACE) does not exist"
	@echo ""
	@kubectl get nodes
endif

.PHONY: check-secrets
check-secrets: ## Verify dev or prod secrets file exists
	@if [ "$(ENV)" = local ]; then \
		echo "  Vault provides local runtime certificates"; \
	else \
		test -n "$(SECRETS_FILE)" || { echo "ERROR: Set SECRETS_FILE for ENV=$(ENV)" >&2; exit 1; }; \
		echo "==> Checking: $(SECRETS_FILE)"; \
		test -f "$(SECRETS_FILE)" || { echo "ERROR: $(SECRETS_FILE) not found" >&2; exit 1; }; \
		grep -q "truststoreJks:" "$(SECRETS_FILE)" || echo "  ⚠ truststoreJks not found"; \
		grep -q "serverKeystoreJks:" "$(SECRETS_FILE)" || echo "  ⚠ serverKeystoreJks not found"; \
		grep -q "clientKeystoreJks:" "$(SECRETS_FILE)" || echo "  ⚠ clientKeystoreJks not found"; \
		echo "  Secrets check complete"; \
	fi

.PHONY: pre-deploy-check
pre-deploy-check: validate check-cluster ## Run all pre-deployment checks
	@echo "==> Pre-deploy checks passed"

.PHONY: test
test: test-render lint ## Run all tests

.PHONY: test-render
test-render: _check-values ## Test template rendering
	@echo "==> Rendering templates..."
	@helm template $(RELEASE_NAME) $(CHART_PATH) $(VALUES_FILES) --namespace $(NAMESPACE) >/dev/null
	@echo "==> Render successful"

.PHONY: lint
lint: _check-values ## Helm lint
	@helm lint $(CHART_PATH) $(VALUES_FILES)

.PHONY: template
template: _check-values ## Render full manifests to stdout
	@helm template $(RELEASE_NAME) $(CHART_PATH) -n $(NAMESPACE) $(VALUES_FILES)

.PHONY: debug
debug: _check-values ## Show resolved values and rendered templates
	@echo "ENV=$(ENV) NS=$(NAMESPACE) RELEASE=$(RELEASE_NAME)"
	@echo "VALUES: $(VALUES_FILES)"
	@echo ""
	@helm template $(RELEASE_NAME) $(CHART_PATH) -n $(NAMESPACE) $(VALUES_FILES) --debug

# ============================================
# Status & Health
# ============================================

.PHONY: status
status: ## Show status of all resources in the namespace
	@echo "==> Status: $(RELEASE_NAME) in $(NAMESPACE)"
	@echo ""
	@echo "Pods:"
	@kubectl get pods -n $(NAMESPACE) -o wide
	@echo ""
	@echo "Services:"
	@kubectl get svc -n $(NAMESPACE)
	@echo ""
	@echo "PVCs:"
	@kubectl get pvc -n $(NAMESPACE) 2>/dev/null || echo "  (none)"
	@echo ""
	@echo "Jobs:"
	@kubectl get jobs -n $(NAMESPACE) 2>/dev/null || echo "  (none)"

.PHONY: healthcheck
healthcheck: ## Check all pods are running and error-free
	@bash $(MAKESCRIPTS)/healthcheck.sh "$(NAMESPACE)" "$(RELEASE_NAME)"

# ============================================
# Logs
# ============================================

.PHONY: logs-server
logs-server: ## View federator-server logs
	@kubectl logs -l app=federator-server -n $(NAMESPACE) --tail=100 -c federator-server -f

.PHONY: logs-client
logs-client: ## View federator-client logs
	@kubectl logs -l app=federator-client -n $(NAMESPACE) --tail=100 -c federator-client -f

.PHONY: logs-opa
logs-opa: ## View OPA logs
	@kubectl logs -l app=opa -n $(NAMESPACE) --tail=100 -f

.PHONY: logs
logs: ## Show last 50 lines from all pods
	@for pod in $$(kubectl get pods -n $(NAMESPACE) -o jsonpath='{.items[*].metadata.name}' 2>/dev/null); do \
		echo "━━━ $$pod ━━━"; \
		kubectl logs $$pod -n $(NAMESPACE) --tail=50 --all-containers 2>/dev/null || echo "  (no logs)"; \
		echo ""; \
	done

# ============================================
# Port Forwarding
# ============================================

.PHONY: port-forward-all
port-forward-all: ## Forward Kafka UI (8088), Valkey UI (5540), JobRunr (8085), Vault UI (8200), OPA (8181)
	@bash $(MAKESCRIPTS)/portforward.sh "$(NAMESPACE)" "$(RELEASE_NAME)" start

.PHONY: stop-port-forwards
stop-port-forwards: ## Stop all port forwards
	@bash $(MAKESCRIPTS)/portforward.sh "$(NAMESPACE)" "$(RELEASE_NAME)" stop

.PHONY: port-forward-status
port-forward-status: ## Show active port forwards
	@bash $(MAKESCRIPTS)/portforward.sh "$(NAMESPACE)" "$(RELEASE_NAME)" status

# ============================================
# Istio
# ============================================

.PHONY: istio-enable
istio-enable: ## Enable Istio injection on namespace
	@kubectl label namespace $(NAMESPACE) istio-injection=enabled --overwrite
	@echo "Istio injection enabled. Restart pods: kubectl rollout restart deployment -n $(NAMESPACE)"

.PHONY: istio-disable
istio-disable: ## Disable Istio injection on namespace
	@kubectl label namespace $(NAMESPACE) istio-injection-
	@echo "Istio injection removed. Restart pods: kubectl rollout restart deployment -n $(NAMESPACE)"

.PHONY: istio-status
istio-status: ## Check Istio status
	@echo "Injection label: $$(kubectl get namespace $(NAMESPACE) -o jsonpath='{.metadata.labels.istio-injection}' 2>/dev/null || echo '(not set)')"
	@echo ""
	@echo "Istio sidecars:"
	@kubectl get pods -n $(NAMESPACE) -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{range .status.containerStatuses[*]}{.name}{" "}{end}{"\n"}{end}' | grep istio-proxy || echo "  None"
	@echo ""
	@echo "Istio resources:"
	@kubectl get gateway,virtualservice,destinationrule,peerauthentication,authorizationpolicy -n $(NAMESPACE) 2>/dev/null || echo "  None"

# ============================================
# Certificates
# ============================================

.PHONY: generate-certs
generate-certs: ## Generate local mTLS certificates (ORG=org1)
	@./scripts/generate-certs.sh "$(ORG)" "$(SECRETS_FILE)"

# ============================================
# Vault Operations
# ============================================

.PHONY: init-vault
init-vault: ## Initialize Vault and create cert-manager token secret (local only)
	@bash $(MAKESCRIPTS)/init_vault.sh "$(ENV)" "$(NAMESPACE)" "$(RELEASE_NAME)"

# ============================================
# Cleanup
# ============================================

.PHONY: uninstall
uninstall: ## Uninstall release and delete PVCs
	@echo "==> Uninstalling $(RELEASE_NAME) from $(NAMESPACE)..."
	@helm uninstall $(RELEASE_NAME) -n $(NAMESPACE) --wait
	@kubectl delete pvc -l app.kubernetes.io/instance=$(RELEASE_NAME) -n $(NAMESPACE) 2>/dev/null || true
	@echo "==> Uninstalled"

.PHONY: uninstall-keep-data
uninstall-keep-data: ## Uninstall release but keep PVCs
	@helm uninstall $(RELEASE_NAME) -n $(NAMESPACE) --wait
	@echo "Uninstalled (PVCs preserved)"

.PHONY: destroy-cluster
destroy-cluster: ## Delete Kind cluster (local only)
ifeq ($(ENV),local)
	@kind delete cluster --name federator-suite-kind-cluster
	@echo "Cluster destroyed"
else
	@echo "ERROR: destroy-cluster only works with ENV=local" && exit 1
endif

.PHONY: clean
clean: ## Clean generated files (Chart.lock, certs)
	@rm -rf Chart.lock certs/
	@echo "Cleaned"

.PHONY: clean-all
clean-all: uninstall destroy-cluster clean ## Full cleanup (uninstall + destroy cluster + clean)
