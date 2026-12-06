#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

CONF=/var/lib/local/certbot
LOG=/var/cache/local/certbot/logs
ACME='/run/local/nginx/acme'

mkdir -v -p -- "$LOG"

WANTED="$(sed -E -e '/^#/d' -e '/^$/d' -- /usr/local/etc/default/certbot*.env)"
readarray -t -- SITES <<< "$WANTED"

CERTBOT=(
  /opt/python3/certbot/bin/certbot
  certonly
  --non-interactive --agree-tos
  --cert-name "$HOSTNAME"
  --keep-until-expiring
  --expand
  --work-dir /var/tmp
  --webroot
  --webroot-path "$ACME"
  --config-dir "$CONF"
  --logs-dir "$LOG"
  --email "$USER@$HOSTNAME"
)

for SITE in "${SITES[@]}"; do
  if [[ -n $SITE ]]; then
    CERTBOT+=(--domains "$SITE")
  fi
done

PYTHONPATH=/opt/python3/certbot exec -- "${CERTBOT[@]}"
