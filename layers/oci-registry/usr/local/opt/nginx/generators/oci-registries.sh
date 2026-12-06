#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit
shopt -u failglob

RUN="$1"

REGISTRIES=()
for SOCK in /run/local/oci-registry/proxy/*/listen.sock; do
  DIR="${SOCK%/*}"
  BASE="${DIR##*/}"
  REGISTRIES+=("${BASE#'proxy-'}")
done

IFS=','
/usr/local/libexec/m4.sh -D"ENV_REGISTRIES=${REGISTRIES[*]}" /usr/local/opt/oci-registry/server.nginx | sponge -- "$RUN/http.d/oci-registry.nginx"
unset -- IFS
