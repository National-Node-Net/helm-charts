# Deployment Guide

## Local (KIND)

```bash
./scripts/check-prereqs.sh                # 1. Verify tools installed
make deploy-local                 # 2. Deploy (creates cluster + installs chart)
make healthcheck                  # 3. Verify pods, processes, logs
make port-forward-all                     # 4. Access UIs (JobRunr :8085, Kafka :8088, Valkey :5540, OPA :8181)
```

## Cloud (EKS / AKS / GKE)

Supply your own values files for a manual cloud deployment. Set `NAMESPACE` if your release uses a different namespace.

```bash
make pre-deploy-check ENV=dev VALUES_FILE=/path/to/values.yaml SECRETS_FILE=/path/to/secrets.yaml
make deploy ENV=dev VALUES_FILE=/path/to/values.yaml SECRETS_FILE=/path/to/secrets.yaml
make healthcheck ENV=dev          # 3. Verify pods, processes, logs
make istio-status ENV=dev         # 4. Verify Istio sidecars + resources
make port-forward-all ENV=dev     # 5. Access UIs
```

## Iterative Updates

```bash
make upgrade ENV=dev VALUES_FILE=/path/to/values.yaml SECRETS_FILE=/path/to/secrets.yaml
make healthcheck ENV=dev          # Verify
```

## Teardown

```bash
make stop-port-forwards                   # Stop port forwards
make uninstall ENV=dev            # Uninstall release + delete PVCs
make destroy-cluster                      # Delete KIND cluster (local only)
```
