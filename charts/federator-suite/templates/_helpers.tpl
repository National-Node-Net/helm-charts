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

{{- define "federator-suite.image" -}}
{{ .repository }}:{{ .tag }}{{ with .digest }}@{{ . }}{{ end }}
{{- end -}}
