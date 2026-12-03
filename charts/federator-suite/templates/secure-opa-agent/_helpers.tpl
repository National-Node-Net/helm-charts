{{- define "secureopa.name" -}}
{{- default (printf "%s-secure-opa-agent" .Release.Name) .Values.secureOpaAgent.deploymentName }}
{{- end }}

{{- define "secureopa.serviceAccountName" -}}
{{- default (printf "%s-secure-opa-agent" .Release.Name) .Values.secureOpaAgent.serviceAccount.name }}
{{- end }}
