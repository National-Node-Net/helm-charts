{{- define "secureopa.name" -}}
{{- default (printf "%s-opa" .Release.Name) .Values.secureOpaAgent.deploymentName }}
{{- end }}

{{- define "secureopa.serviceAccountName" -}}
{{- default (printf "%s-opa" .Release.Name) .Values.secureOpaAgent.serviceAccount.name }}
{{- end }}
