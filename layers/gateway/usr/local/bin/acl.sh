#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

LIB='/var/lib/local/nginx'
PASSWD="$LIB/gateway.htpasswd"

touch -- "$PASSWD"

HR="$("${0%/*}/../libexec/hr.sh")"
printf -- '%s\n%q\n%s\n' "$HR" "$PASSWD" "$HR"

ARGV=(htpasswd -b -- "$PASSWD" "$@")
if (($#)); then
  "${ARGV[@]}"
fi
cat -- "$PASSWD"
