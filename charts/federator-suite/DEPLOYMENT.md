# Deployment Guide

## Local (KIND)

```bash
./scripts/check-prereqs.sh                # 1. Verify tools installed
make deploy-local ORG=bcc                 # 2. Deploy (creates cluster + installs chart)
make healthcheck ORG=bcc                  # 3. Verify pods, processes, logs
make port-forward-all                     # 4. Access UIs (JobRunr :8085, Kafka :8088, Valkey :5540, OPA :8181)
```

## Cloud (EKS / AKS / GKE)

```bash
make pre-deploy-check ENV=dev ORG=bcc     # 1. Validate config, cluster, secrets
make deploy ENV=dev ORG=bcc               # 2. Deploy (builds deps + installs chart)
make healthcheck ENV=dev ORG=bcc          # 3. Verify pods, processes, logs
make istio-status ENV=dev ORG=bcc         # 4. Verify Istio sidecars + resources
make port-forward-all ENV=dev ORG=bcc     # 5. Access UIs
```

## Iterative Updates

```bash
make upgrade ENV=dev ORG=bcc              # Fast upgrade (skips pre-checks)
make healthcheck ENV=dev ORG=bcc          # Verify
```

## Teardown

```bash
make stop-port-forwards                   # Stop port forwards
make uninstall ENV=dev ORG=bcc            # Uninstall release + delete PVCs
make destroy-cluster                      # Delete KIND cluster (local only)
```
