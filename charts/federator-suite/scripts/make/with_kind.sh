#!/usr/bin/env bash

# Usage: bash with_kind.sh <cluster-name> <command> [args...]
# Run a command against the named kind cluster using an isolated kubeconfig.
# This leaves the caller's kubeconfig and active context alone.

set -euo pipefail

cluster="${1:?kind cluster name is required}"
shift

kubeconfig="$(mktemp)"
# The file contains cluster credentials and is removed when the wrapper exits.
# Background commands can outlive the wrapper, so they cannot rely on this file.
trap 'rm -f "$kubeconfig"' EXIT
export KUBECONFIG="$kubeconfig"
# Prevent Helm environment overrides from selecting a different API server.
unset HELM_KUBECONTEXT HELM_KUBEAPISERVER

# Kind lifecycle commands use the temporary path for their kubeconfig updates.
if [[ "$1" != kind ]]; then
  kind get kubeconfig --name "$cluster" > "$KUBECONFIG"
  [[ -s "$KUBECONFIG" ]]
fi

"$@"
