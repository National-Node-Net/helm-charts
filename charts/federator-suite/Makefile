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
	@echo "  KIND_CLUSTER         kind cluster name (default: federator-suite-kind-cluster)"
	@echo "  RELEASE_NAME         helm release name (default: federator-suite)"
	@echo "  NAMESPACE            kubernetes namespace (default: ia-federation)"
	@echo "  VALUES_FILE          path to additional Helm values (optional)"
	@echo "  ORG                  organisation identifier for generate-certs (default: org1)"
	@echo "  TYPE                 image registry type for image_pull_secrets (default: aws)"
	@echo "  CREDS                registry credentials json for image_pull_secrets"
	@echo ""
	@echo "Examples:"
	@echo "  make deploy-local"
	@echo "  make validate"

# ============================================
# Configuration
# ============================================

ENV ?= local
ifneq ($(ENV),local)
$(error ENV=$(ENV) is unsupported. This Makefile targets local Kind)
endif

KIND_CLUSTER ?= federator-suite-kind-cluster
NAMESPACE ?= ia-federation
RELEASE_NAME ?= federator-suite
ORG ?= org1
CHART_PATH = .
MAKESCRIPTS = scripts/make
WITH_KIND = bash $(MAKESCRIPTS)/with_kind.sh "$(KIND_CLUSTER)"
KUBECTL = $(WITH_KIND) kubectl
HELM = $(WITH_KIND) helm
TYPE ?= aws
CREDS ?=

VALUES_FILES = \
	-f values/common-values.yaml \
	-f values/kafka.yaml \
	-f values/valkey.yaml \
	-f values/vault.yaml \
	-f values/certificate-manager.yaml \
	-f values/secure-opa-agent.yaml \
	-f values/federator.yaml \
	-f values/istio.yaml \
	-f values/local/local.yml \
	-f values/images.yaml \
	$(if $(strip $(VALUES_FILE)),-f "$(VALUES_FILE)")

# ============================================
# Deploy
# ============================================

.PHONY: deploy
deploy: ## Deploy Federator Suite to local Kind
	@echo "==> Deploying to Kind (NS=$(NAMESPACE))..."
	@$(MAKE) pre-deploy-check
	@$(MAKE) setup_cluster
	@$(MAKE) build_deps
	@$(MAKE) install_strimzio
	@$(MAKE) install_vault_secrets_operator
	@$(MAKE) _istio-inject-if-enabled
	@echo "==> Installing chart..."
	@$(HELM) upgrade --install $(RELEASE_NAME) $(CHART_PATH) -n $(NAMESPACE) $(VALUES_FILES) --timeout 10m
	@echo "==> Waiting for applications..."
	@$(KUBECTL) rollout status -n $(NAMESPACE) deployment/$(RELEASE_NAME)-federator-server --timeout=10m
	@$(KUBECTL) rollout status -n $(NAMESPACE) deployment/$(RELEASE_NAME)-federator-client --timeout=10m
	@$(MAKE) _verify
	@echo "==> Deployment complete!"

.PHONY: deploy-local
deploy-local: deploy ## Deploy to local Kind cluster

.PHONY: upgrade
upgrade: _check-values ## Fast Helm upgrade for local development
	@echo "==> Upgrading $(RELEASE_NAME) in $(NAMESPACE) on Kind..."
	@$(KUBECTL) delete configmap federator-server-properties federator-client-properties -n $(NAMESPACE) 2>/dev/null || true
	@$(HELM) upgrade $(RELEASE_NAME) $(CHART_PATH) -n $(NAMESPACE) $(VALUES_FILES)
	@echo "==> Upgrade complete!"

# ============================================
# Internal Targets
# ============================================

.PHONY: setup_cluster
setup_cluster:
	@echo "==> Ensuring Kind cluster $(KIND_CLUSTER)..."
	@clusters=$$(kind get clusters) || exit; \
	if ! printf '%s\n' "$$clusters" | grep -Fxq "$(KIND_CLUSTER)"; then \
		$(WITH_KIND) kind create cluster --name "$(KIND_CLUSTER)" --config kind-config.yaml; \
	fi
	@$(WITH_KIND) bash -o pipefail -c 'kubectl create namespace "$$1" --dry-run=client -o yaml | kubectl apply -f -' _ "$(NAMESPACE)"
	@$(KUBECTL) label namespace $(NAMESPACE) istio-injection=enabled --overwrite || true

.PHONY: build_deps
build_deps:
	@bash $(MAKESCRIPTS)/build_deps.sh

.PHONY: install_strimzio
install_strimzio: _check-values ## Install or verify the Strimzi prerequisite when bundled Kafka is enabled
	@# Only install Strimzi when the resolved chart creates bundled Kafka resources.
	@if helm template $(RELEASE_NAME) $(CHART_PATH) -n $(NAMESPACE) $(VALUES_FILES) 2>/dev/null | grep -q 'apiVersion: kafka.strimzi.io/v1'; then \
		$(WITH_KIND) bash $(MAKESCRIPTS)/install_strimzio.sh; \
	else \
		echo "==> External Kafka configured; skipping Strimzi installation"; \
	fi

.PHONY: install_vault_secrets_operator
install_vault_secrets_operator: ## Install or verify the Vault Secrets Operator prerequisite
	@$(WITH_KIND) bash $(MAKESCRIPTS)/install_vault_secrets_operator.sh

.PHONY: image_pull_secrets
image_pull_secrets: ## Create or refresh a registry image-pull Secret
	@$(WITH_KIND) bash $(MAKESCRIPTS)/image_pull_secrets.sh "$(NAMESPACE)" "$(TYPE)" '$(CREDS)'

.PHONY: _istio-inject-if-enabled
_istio-inject-if-enabled: _check-values
	@ISTIO_ENABLED=$$(helm template $(RELEASE_NAME) $(CHART_PATH) -n $(NAMESPACE) $(VALUES_FILES) 2>/dev/null | \
	grep -B2 "kind: Gateway" | grep -q "networking.istio.io" && echo "true" || echo "false"); \
	if [ "$$ISTIO_ENABLED" = "true" ]; then \
	$(KUBECTL) label namespace $(NAMESPACE) istio-injection=enabled --overwrite 2>/dev/null || true; \
	echo "  Istio injection enabled"; \
	fi

.PHONY: _verify
_verify:
	@echo ""
	@echo "Pods:"
	@$(KUBECTL) get pods -n $(NAMESPACE)
	@echo ""
	@echo "Services:"
	@$(KUBECTL) get svc -n $(NAMESPACE)

# ============================================
# Validation & Testing
# ============================================

.PHONY: validate
validate: _check-values ## Validate configuration before deployment
	@echo "==> Validating (Kind/$(NAMESPACE))..."
	@helm lint $(CHART_PATH) $(VALUES_FILES)
	@echo "  Validation passed"

.PHONY: _check-values
_check-values:
	@if [ -n "$(VALUES_FILE)" ]; then test -f "$(VALUES_FILE)" || (echo "ERROR: $(VALUES_FILE) not found" >&2 && exit 1); fi

.PHONY: check-cluster
check-cluster: ## Check local Kind cluster connectivity
	@echo "==> Cluster check..."
	@clusters=$$(kind get clusters) || exit; \
	if printf '%s\n' "$$clusters" | grep -Fxq "$(KIND_CLUSTER)"; then \
		$(KUBECTL) cluster-info && \
		($(KUBECTL) get namespace $(NAMESPACE) 2>/dev/null || echo "  ⚠ Namespace $(NAMESPACE) does not exist (will be created)"); \
	else \
		echo "  Kind cluster will be created by setup_cluster"; \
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
	@echo "KIND_CLUSTER=$(KIND_CLUSTER) NS=$(NAMESPACE) RELEASE=$(RELEASE_NAME)"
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
	@$(KUBECTL) get pods -n $(NAMESPACE) -o wide
	@echo ""
	@echo "Services:"
	@$(KUBECTL) get svc -n $(NAMESPACE)
	@echo ""
	@echo "PVCs:"
	@$(KUBECTL) get pvc -n $(NAMESPACE) 2>/dev/null || echo "  (none)"
	@echo ""
	@echo "Jobs:"
	@$(KUBECTL) get jobs -n $(NAMESPACE) 2>/dev/null || echo "  (none)"

.PHONY: healthcheck
healthcheck: ## Check all pods are running and error-free
	@$(WITH_KIND) bash $(MAKESCRIPTS)/healthcheck.sh "$(NAMESPACE)" "$(RELEASE_NAME)"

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
	@$(KUBECTL) label namespace $(NAMESPACE) istio-injection=enabled --overwrite
	@echo 'Istio injection enabled. Restart pods with $(KUBECTL) rollout restart deployment -n $(NAMESPACE)'

.PHONY: istio-disable
istio-disable: ## Disable Istio injection on namespace
	@$(KUBECTL) label namespace $(NAMESPACE) istio-injection-
	@echo 'Istio injection removed. Restart pods with $(KUBECTL) rollout restart deployment -n $(NAMESPACE)'

.PHONY: istio-status
istio-status: ## Check Istio status
	@echo "Injection label: $$($(KUBECTL) get namespace $(NAMESPACE) -o jsonpath='{.metadata.labels.istio-injection}' 2>/dev/null || echo '(not set)')"
	@echo ""
	@echo "Istio sidecars:"
	@$(KUBECTL) get pods -n $(NAMESPACE) -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{range .status.containerStatuses[*]}{.name}{" "}{end}{"\n"}{end}' | grep istio-proxy || echo "  None"
	@echo ""
	@echo "Istio resources:"
	@$(KUBECTL) get gateway,virtualservice,destinationrule,peerauthentication,authorizationpolicy -n $(NAMESPACE) 2>/dev/null || echo "  None"

# ============================================
# Certificates
# ============================================

.PHONY: generate-certs
generate-certs: ## Generate local mTLS certificates (ORG=org1)
	@./scripts/generate-certs.sh "$(ORG)"

# ============================================
# Vault Operations
# ============================================

.PHONY: init-vault
init-vault: ## Initialize Vault and create cert-manager token secret (local only)
	@$(WITH_KIND) bash $(MAKESCRIPTS)/init_vault.sh local "$(NAMESPACE)" "$(RELEASE_NAME)"

# ============================================
# Cleanup
# ============================================

.PHONY: uninstall
uninstall: ## Uninstall release and delete PVCs
	@echo "==> Uninstalling $(RELEASE_NAME) from $(NAMESPACE)..."
	@$(HELM) uninstall $(RELEASE_NAME) -n $(NAMESPACE) --wait
	@$(KUBECTL) delete pvc -l app.kubernetes.io/instance=$(RELEASE_NAME) -n $(NAMESPACE) 2>/dev/null || true
	@echo "==> Uninstalled"

.PHONY: uninstall-keep-data
uninstall-keep-data: ## Uninstall release but keep PVCs
	@$(HELM) uninstall $(RELEASE_NAME) -n $(NAMESPACE) --wait
	@echo "Uninstalled (PVCs preserved)"

.PHONY: destroy-cluster
destroy-cluster: ## Delete the local Kind cluster
	@$(WITH_KIND) kind delete cluster --name "$(KIND_CLUSTER)"
	@echo "Cluster destroyed"

.PHONY: clean
clean: ## Clean generated files (Chart.lock, certs)
	@rm -rf Chart.lock certs/
	@echo "Cleaned"

.PHONY: clean-all
clean-all: uninstall destroy-cluster clean ## Full cleanup (uninstall + destroy cluster + clean)
