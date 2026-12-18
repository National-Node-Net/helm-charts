{{/*
Expand the name of the chart.
*/}}
{{- define "federator-suite.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "federator-suite.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "federator-suite.labels" -}}
helm.sh/chart: {{ include "federator-suite.chart" . }}
{{ include "federator-suite.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "federator-suite.selectorLabels" -}}
app.kubernetes.io/name: {{ include "federator-suite.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Federator Server labels
*/}}
{{- define "federator-suite.server.labels" -}}
helm.sh/chart: {{ include "federator-suite.chart" . }}
app: federator-server
{{ include "federator-suite.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/component: server
{{- end }}

{{/*
Federator Client labels
*/}}
{{- define "federator-suite.client.labels" -}}
helm.sh/chart: {{ include "federator-suite.chart" . }}
app: federator-client
{{ include "federator-suite.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/component: client
{{- end }}

{{/*
Server full name (with release prefix for multi-org)
*/}}
{{- define "federator-suite.server.fullname" -}}
{{- printf "%s-federator-server" .Release.Name }}
{{- end }}

{{/*
Istio sidecar annotation
*/}}
{{- define "federator-suite.istio.inject" -}}
{{- if .Values.serviceMesh.istio.enabled }}
sidecar.istio.io/inject: "true"
{{- else }}
sidecar.istio.io/inject: "false"
{{- end }}
{{- end }}

{{/* ======================================================================
     Vault Helpers
     ====================================================================== */}}

{{/*
Cloud provider — derived from global.clusterType or explicit vault.cloudProvider.
Mapping: eks → aws, aks → azure, gke → gcp.
Explicit vault.cloudProvider always wins if set.
Returns empty string when vault.devMode is true (local/KIND deployment).
*/}}
{{- define "federator-suite.cloudProvider" -}}
{{- if .Values.vault.devMode -}}
{{- /* devMode: no cloud provider needed */ -}}
{{- else if .Values.vault.cloudProvider }}
{{- .Values.vault.cloudProvider }}
{{- else }}
{{- $ct := .Values.global.clusterType | default "" }}
{{- if eq $ct "eks" }}aws
{{- else if eq $ct "aks" }}azure
{{- else if eq $ct "gke" }}gcp
{{- else }}
{{- fail (printf "ERROR: Cannot determine cloud provider from global.clusterType '%s' — expected: eks, aks, or gke. Set vault.cloudProvider explicitly or enable vault.devMode for local deployment." $ct) }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Vault internal address
Returns the HTTP address of the Vault leader within the cluster.
*/}}
{{- define "federator-suite.vault.addr" -}}
{{- $replicas := .Values.vault.ha.replicas | default 1 | int }}
{{- if gt $replicas 1 }}
{{- printf "http://%s-vault-active.%s.svc.cluster.local:8200" .Release.Name .Release.Namespace }}
{{- else }}
{{- printf "http://%s-vault.%s.svc.cluster.local:8200" .Release.Name .Release.Namespace }}
{{- end }}
{{- end }}

{{/*
Vault service account name
*/}}
{{- define "federator-suite.vault.serviceAccountName" -}}
{{- if .Values.vault.serviceAccount.name }}
{{- .Values.vault.serviceAccount.name }}
{{- else }}
{{- printf "%s-vault-sa" .Release.Name }}
{{- end }}
{{- end }}

{{- define "federator-suite.image" -}}
{{ .repository }}:{{ .tag }}{{ with .digest }}@{{ . }}{{ end }}
{{- end -}}
