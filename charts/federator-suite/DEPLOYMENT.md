# Deployment Guide

## Local (KIND)

```bash
./scripts/check-prereqs.sh                # 1. Verify tools installed
make deploy-local                 # 2. Deploy (creates cluster + installs chart)
make healthcheck                  # 3. Verify pods, processes, logs
make port-forward-all                     # 4. Access UIs (JobRunr :8085, Kafka :8088, Valkey :5540, OPA :8181)
```

## Iterative Updates

```bash
make upgrade
make healthcheck
```

## Teardown

```bash
make stop-port-forwards                   # Stop port forwards
make uninstall                            # Uninstall release + delete PVCs
make destroy-cluster                      # Delete KIND cluster (local only)
```
