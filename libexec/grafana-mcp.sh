#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

cd -- "${0%/*}/.."

umask 077
WORK="$(mktemp -d)"
trap 'rm -fr -- "$WORK"' EXIT

HOST="$(jq -e --raw-output '.ENV_INTERNAL_FQDN' < .facts/machines/nuc/.json)"

CA="$(sq --batch --quiet decrypt -- .encrypted/mtls.ca.pem.asc)"
./var/nix/bin/openssl x509 -out "$WORK/ca.crt" <<< "$CA"
REQ=(
  ./var/nix/bin/openssl req -newkey ec -pkeyopt ec_paramgen_curve:P-256 -noenc
  -subj /CN=codex-grafana -days 1
  -addext "basicConstraints=critical,CA:FALSE"
  -addext extendedKeyUsage=clientAuth
  -CA "$WORK/ca.crt" -CAkey /dev/stdin
  -keyout "$WORK/client.crt.key" -out "$WORK/client.crt"
)
"${REQ[@]}" <<< "$CA"
unset -- CA

SNI="grafana-mcp.$HOST"
./var/nix/bin/haproxy -- /dev/stdin <<- EOF
	listen grafana
	  mode http
	  bind 127.0.0.1:3001
	  timeout connect 5s
	  timeout client 1h
	  timeout server 1h
	  http-request deny unless { hdr(host) -i 127.0.0.1:3001 } { path /mcp }
	  http-request deny if { hdr_cnt(origin) gt 0 }
	  server nuc $HOST:8443 send-proxy ssl sni str($SNI) verify required verifyhost $SNI ca-file $WORK/ca.crt crt $WORK/client.crt
EOF
