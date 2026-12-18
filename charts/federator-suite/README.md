# Federator Suite Helm Chart

Helm chart for deploying Federator Suite to local KIND and cloud Kubernetes (EKS, AKS, GKE).

## Index

- [Quick Start](#quick-start)
- [Directory Structure](#directory-structure)
- [Configuration Switches](#configuration-switches)
- [Values Precedence](#values-precedence)
- [Make Commands](#make-commands)
- [Prerequisites](#prerequisites)
- [Troubleshooting](#troubleshooting)

## Quick Start

### Local (KIND)

```bash
make deploy-local
```

### Dev (EKS / AKS / GKE)

For a manual cloud deployment, supply your environment and secrets files. Set `NAMESPACE` if your release uses a different namespace.

```bash
make deploy ENV=dev VALUES_FILE=/path/to/values.yaml SECRETS_FILE=/path/to/secrets.yaml
```

### Iterative Update

```bash
make upgrade ENV=dev VALUES_FILE=/path/to/values.yaml SECRETS_FILE=/path/to/secrets.yaml
```

## Directory Structure

```text
federator-suite/
├── Chart.yaml                  # Chart metadata and dependencies
├── Makefile                    # Deploy / test / cleanup commands
├── kind-config.yaml            # KIND cluster config
├── scripts/
│   ├── check-prereqs.sh        # Checks required tools
│   ├── generate-certs.sh       # Generates local certs, updates secrets values
│   └── make/                   # Makefile helper scripts
│       ├── build_deps.sh        # Builds chart dependencies
│       ├── healthcheck.sh       # Checks deployed services
│       ├── image_pull_secrets.sh # Creates/refreshes registry pull Secret
│       ├── init_vault.sh         # Initializes a local Vault server
│       ├── install_strimzio.sh  # Installs/verifies Strimzi for bundled Kafka
│       ├── install_vault_secrets_operator.sh # Installs/verifies VSO prerequisite
│       └── portforward.sh       # Manages local service port forwards
├── templates/
│   ├── _helpers.tpl            # Shared helper functions
│   ├── NOTES.txt               # Post-install summary (shown by Helm)
│   ├── VALIDATION.yaml         # Pre-install/pre-upgrade validation hook
│   ├── server/                 # Federator server resources
│   ├── client/                 # Federator client resources
│   ├── configmaps/             # Application config
│   ├── secrets/                # Kubernetes Secret templates
│   ├── vault/                  # Vault sidecar setup ConfigMap + supporting RBAC/SA
│   ├── certificate-manager/    # Certificate manager deployment, ephemeral storage, secrets
│   ├── opa/                    # OPA (Open Policy Agent) PDP — Deployment, Service, ConfigMap, SA
│   ├── istio/                  # Optional Istio resources
│   ├── kafka-ui/               # Kafka UI resources
│   └── valkey-ui/              # Valkey UI resources
├── files/
│   └── opa-policies/            # Rego policy files loaded verbatim into the OPA ConfigMap
├── values/
│   ├── common-values.yaml      # Global defaults
│   ├── kafka.yaml               # Kafka defaults + external toggle
│   ├── valkey.yaml               # Valkey defaults + external toggle
│   ├── vault.yaml                # Vault defaults (HA Raft, auto-unseal, dev mode)
│   ├── certificate-manager.yaml  # Certificate manager defaults
│   ├── secure-opa-agent.yaml     # Secure OPA Agent defaults
│   ├── federator.yaml          # Server/client defaults
│   ├── istio.yaml              # Istio defaults
│   └── local/                   # Shared KIND configuration (local.yml)
└── charts/                     # Vendored dependency charts (valkey, vault)
```

## Configuration Switches

| Switch | Default | Effect |
|--------|---------|--------|
| `kafka.external` | `false` | `false` = Strimzi-managed Kafka in-cluster · `true` = External (MSK, Event Hubs, Managed Kafka) |
| `kafka.enabled` | `false` | Enables bundled Kafka resources when using in-cluster Kafka |
| `valkey.external` | `false` | `false` = Valkey in-cluster · `true` = External Redis/Memorystore |
| `valkey.enabled` | `true` | Controls Valkey subchart. Set `false` when external |
| `vault.cloudProvider` | (auto) | Cloud provider for auto-unseal. Auto-derived from `global.clusterType` (`eks`→`aws`, `aks`→`azure`, `gke`→`gcp`). Set explicitly to override. |
| `vault.devMode` | `false` | Use in-memory Vault without KMS auto-unseal (for KIND/local development) |
| `opa.enabled` | `true` | Deploys the OPA (Open Policy Agent) PDP as its own Deployment + ClusterIP Service (not a sidecar). No PEP wired up to it yet — infra ready for future policy integration. |
| `serviceMesh.istio.enabled` | `false` | Deploys Istio resources (Gateway, VirtualService, DestinationRule, PeerAuthentication, AuthorizationPolicy). OPA always opts out of sidecar injection regardless of this switch. |
| `kafka.ui.enabled` | `false` | Deploy Kafka UI |
| `valkey.ui.enabled` | `false` | Deploy Valkey UI |

## Values Precedence

The Makefile passes values to Helm in this order. Later files take precedence.

1. Component defaults in `values/`.
2. `values/local/local.yml` for KIND.
3. `VALUES_FILE`, if supplied. For manual dev and prod deployments, it must contain the target environment and organisation configuration.
4. `SECRETS_FILE`, if supplied. The dev and prod pre-deployment checks require it.

Dependencies (local Valkey/Vault subcharts) are built automatically by `make deploy*`. When the resolved values use bundled Kafka, deployment also installs or verifies the Strimzi operator and waits for its CRDs before installing the suite chart. Deployment always installs or verifies the Vault Secrets Operator prerequisite. Set `STRIMZI_VERSION` or `VSO_VERSION` to pin an operator chart version if required.

## Make Commands

The chart commands below use local values by default. To run them against cloud configuration, pass `ENV`, `VALUES_FILE`, and any required `SECRETS_FILE` as in the dev example above.

| Command | Purpose |
|---|---|
| **Deploy** | |
| `make deploy ENV=dev VALUES_FILE=/path/to/values.yaml SECRETS_FILE=/path/to/secrets.yaml` | Full deploy with pre-checks |
| `make deploy-local` | Deploy to local KIND cluster |
| `make upgrade ENV=dev VALUES_FILE=/path/to/values.yaml SECRETS_FILE=/path/to/secrets.yaml` | Fast Helm upgrade (no pre-checks) |
| **Validation** | |
| `make pre-deploy-check` | Run all pre-deploy checks |
| `make validate` | Validate config files + lint |
| `make check-cluster` | Check cluster connectivity |
| `make check-secrets ENV=dev SECRETS_FILE=/path/to/secrets.yaml` | Verify secrets file exists |
| `make image_pull_secrets` | Create or refresh a registry image-pull Secret |
| **Testing** | |
| `make test` | Run test-render + lint |
| `make test-render` | Render templates, catch issues early |
| `make lint` | Helm lint |
| `make template` | Render full manifests to stdout |
| `make debug` | Show resolved values + rendered templates |
| **Status & Health** | |
| `make status ENV=dev` | Show all pods, services, PVCs, jobs |
| `make healthcheck ENV=dev` | Pod readiness + process checks + error scan |
| **Logs** | |
| `make logs-server` | Tail federator-server logs |
| `make logs-client` | Tail federator-client logs |
| `make logs-opa` | Tail OPA logs |
| `make logs` | Last 50 lines from all pods |
| **Port Forwarding** | |
| `make port-forward-all` | Forward Kafka UI (8088), Valkey UI (5540), JobRunr (8085), Vault UI (8200), OPA (8181) |
| `make stop-port-forwards` | Kill all port forwards |
| `make port-forward-status` | Show active port forwards |
| **Istio** | |
| `make istio-enable ENV=dev` | Enable Istio injection on namespace |
| `make istio-disable ENV=dev` | Disable Istio injection on namespace |
| `make istio-status ENV=dev` | Check Istio injection, sidecars, resources |
| **Certificates** | |
| `make generate-certs ORG=org1` | Generate local mTLS certificates |
| **Cleanup** | |
| `make uninstall ENV=dev` | Uninstall release + delete PVCs |
| `make uninstall-keep-data ENV=dev` | Uninstall release, keep PVCs |
| `make destroy-cluster` | Delete KIND cluster (local only) |
| `make clean` | Clean generated files (Chart.lock, certs) |
| `make clean-all ENV=local` | Uninstall + destroy cluster + clean |

## Prerequisites

- [Kubectl](https://kubernetes.io/docs/tasks/tools/) (v1.28+), [Helm](https://helm.sh/) (v3.12+), [Make](https://www.gnu.org/software/make/)

Additional for local KIND:

- [Docker](https://www.docker.com/) (v20+), [Kind](https://kind.sigs.k8s.io/) (v0.20+)
- [OpenSSL](https://www.openssl.org/), Java `keytool`, [yq](https://mikefarah.gitbook.io/yq/)

### Local KIND Flow

```bash
./scripts/check-prereqs.sh        # 1. Verify tools
make deploy-local         # 2. Deploy
make healthcheck          # 3. Verify
```

### Secrets

Keep secrets files outside the repo. If you use the local certificate generator, supply `SECRETS_FILE` or place its input in the ignored `values/local/bcc.secrets.json`.

## Troubleshooting

```bash
make healthcheck ENV=dev                                        # Pod/service/process/log check
kubectl logs -l app=federator-server -n helm-ia-federation --tail=100   # Server logs
kubectl logs -l app=federator-client -n helm-ia-federation --tail=100   # Client logs
kubectl get pods -n helm-ia-federation                                  # Pod status
```

### Certificate Issues

```bash
kubectl get secret federator-runtime-certificates -n ia-federation -o yaml  # Verify runtime certificate secret
```
