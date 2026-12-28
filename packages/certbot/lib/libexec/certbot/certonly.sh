#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

CONF=/var/lib/local/certbot
LOG=/var/cache/local/certbot/logs
ACME='/run/local/certbot/acme'

mkdir -v -p -- "$LOG"

WANTED="$(read-list.sh certbot)"
if [[ -z $WANTED ]]; then
  exit 0
fi
readarray -t -- SITES <<< "$WANTED"

CERTBOT=(
  certbot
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

exec -- "${CERTBOT[@]}"
