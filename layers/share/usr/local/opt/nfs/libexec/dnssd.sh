#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

SERVICES="${0%/*}/../services"

E="$(sed -E -e '/^[[:space:]]*#/d' -- "$@" | awk '{ print $1 }')"
readarray -t -- EXPORTS <<< "$E"

export -- EXPORT

FILES=()
mkdir -p -- /etc/systemd/dnssd /etc/avahi/services
for EXPORT in "${EXPORTS[@]}"; do
  if [[ -z $EXPORT ]]; then
    continue
  fi
  NAME="nfs$(systemd-escape -- "$EXPORT")"
  DNSSD="/etc/systemd/dnssd/$NAME.dnssd"
  FILES+=("$DNSSD")

  envsubst < "$SERVICES/nfs.dnssd" > "$DNSSD"
  envsubst < "$SERVICES/nfs.service.xml" > "/etc/avahi/services/$NAME.service"
done

if ((${#FILES[@]})); then
  chown -v -- systemd-resolve:systemd-resolve "${FILES[@]}"
fi
