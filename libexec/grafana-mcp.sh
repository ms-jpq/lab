#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

cd -- "${0%/*}/.."

umask 077
WORK="$(mktemp -d)"
trap 'rm -fr -- "$WORK"' EXIT

HOST="$(jq -e --raw-output '.ENV_INTERNAL_FQDN' < .facts/machines/opnsense/.json)"
SNI="grafana-mcp.$(jq -e --raw-output '.ENV_INTERNAL_FQDN' < .facts/machines/freenas/.json)"

CA=.facts/mtls.intermediate.crt
ISSUE=(./packages/x509/bin/x509.sh --mode client --name codex-grafana --days 1 --in-ca-cert "$CA" --out-cert "$WORK/client.crt")
sq --batch --quiet decrypt -- .facts/mtls.intermediate.key.asc | PATH="$PWD/var/nix/bin:$PATH" "${ISSUE[@]}" > "$WORK/client.crt.key"

./var/nix/bin/haproxy -- /dev/stdin <<- EOF
	listen grafana
	  mode http
	  bind 127.0.0.1:3001
	  timeout connect 5s
	  timeout client 1h
	  timeout server 1h
	  http-request deny unless { hdr(host) -i 127.0.0.1:3001 }
	  http-request deny if { hdr_cnt(origin) gt 0 }
	  server gateway $HOST:8443 send-proxy ssl sni str($SNI) verify required verifyhost $SNI ca-file $CA crt $WORK/client.crt
EOF
