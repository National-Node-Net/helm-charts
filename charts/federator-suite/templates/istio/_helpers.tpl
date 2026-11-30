{{- define "istio.name" -}}
{{ default (printf "%s-federator" .Release.Name) }}
{{- end -}}
