{{ range $_, $value := .Values.secrets }}
---
{{ $value }}
{{ end }}
