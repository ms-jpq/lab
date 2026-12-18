#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
shopt -u failglob

RUN=/run/local/certbot/nginx
LIVE=/var/lib/local/certbot/live

TMP="$(mktemp -- "$RUN/.certs.XXXXXX")"
trap 'rm -f -- "$TMP"' EXIT

for DIR in "$LIVE"/*; do
  if ! [[ -d $DIR ]]; then
    continue
  fi
  printf -- 'ssl_certificate "%s/fullchain.pem";\nssl_certificate_key "%s/privkey.pem";\n' "$DIR" "$DIR" >> "$TMP"
done

mv -f -- "$TMP" "$RUN/certs.nginx"
