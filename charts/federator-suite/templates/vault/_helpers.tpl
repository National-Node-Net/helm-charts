{{/*
Cloud provider — derived from global.clusterType or explicit vault.cloudProvider.
Mapping: eks → aws, aks → azure, gke → gcp.
Explicit vault.cloudProvider always wins if set.
*/}}
{{- define "vault.cloudProvider" -}}
{{- if .Values.vault.cloudProvider }}
{{- .Values.vault.cloudProvider }}
{{- else }}
{{- $ct := .Values.global.clusterType | default "" }}
{{- if eq $ct "eks" }}aws
{{- else if eq $ct "aks" }}azure
{{- else if eq $ct "gke" }}gcp
{{- else }}
{{- fail (printf "ERROR: Cannot determine cloud provider from global.clusterType '%s' — expected: eks, aks, or gke. Set vault.cloudProvider explicitly or set vault.cloudProvider=local for KIND." $ct) }}
{{- end }}
{{- end }}
{{- end }}

{{- define "vault.addr" -}}
{{- if .Values.vault.vault.server.ha.enabled -}}
{{- printf "http://%s-vault-active.%s.svc.cluster.local:8200" .Release.Name .Release.Namespace -}}
{{- else -}}
{{- printf "http://%s-vault.%s.svc.cluster.local:8200" .Release.Name .Release.Namespace -}}
{{- end -}}
{{- end -}}
