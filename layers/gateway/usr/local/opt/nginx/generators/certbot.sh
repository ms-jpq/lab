#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit
shopt -u failglob

RUN="$1"
SSL="$RUN/ssl"
LIVE=/var/lib/local/certbot/live

mkdir -p -- "$SSL"

for DIR in "$LIVE"/*; do
  DOMAIN="${DIR##*/}"
  if ! [[ -d $DIR ]]; then
    continue
  fi
  CHKSUM="$(cat -- "$DIR"/* | b3sum --no-names)"
  DOMAIN="$DOMAIN" CHKSUM="$CHKSUM" envsubst < '/usr/local/opt/certbot/certbot.nginx' | sponge -- "$SSL/$DOMAIN.nginx"
done
