#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
shopt -u failglob

DNSSD_TEMPLATES='/etc/local/nfs/dnssd'

EXPORTS="$(awk -- 'NF && $1 !~ /^#/ { print $1 }' /etc/exports /etc/exports.d/*.exports)"

export -- EXPORT

rm -fr -- /run/systemd/dnssd/nfs*.dnssd
while read -r EXPORT; do
  if [[ -z $EXPORT ]]; then
    continue
  fi
  NAME="nfs$(systemd-escape -- "$EXPORT")"

  if [[ -d /run/systemd/dnssd ]]; then
    envsubst < "$DNSSD_TEMPLATES/nfs.dnssd" | install -m 0644 -o systemd-resolve -g systemd-resolve -- /dev/stdin "/run/systemd/dnssd/$NAME.dnssd"
  fi
done <<< "$EXPORTS"

systemctl --no-block try-reload-or-restart -- systemd-resolved.service
