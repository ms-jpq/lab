#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
shopt -u failglob dotglob

for CONF in /etc/avahi/services/*.service; do
  cp --dereference --remove-destination -- "$CONF" "/run/avahi/services/static-${CONF##*/}"
done

for CONF in /run/avahi/services/static-*.service; do
  if ! [[ -f /etc/avahi/services/${CONF##*/static-} ]]; then
    rm -f -- "$CONF"
  fi
done

declare -A SOURCES=()
for CONF in /usr/lib/systemd/dnssd/*.dnssd /run/systemd/dnssd/*.dnssd /etc/systemd/dnssd/*.dnssd; do
  SOURCES["${CONF##*/}"]="$CONF"
done

for NAME in "${!SOURCES[@]}"; do
  CONF="${SOURCES[$NAME]}"
  if [[ -s $CONF ]]; then
    XML="$(awk -f "${0%/*}/dnssd.awk" /etc/local/avahi/service.xml "$CONF")"
    sponge -- "/run/avahi/services/dnssd-${NAME%.dnssd}.service" <<< "$XML"
  fi
done

for CONF in /run/avahi/services/dnssd-*.service; do
  NAME="${CONF##*/dnssd-}"
  NAME="${NAME%.service}.dnssd"
  if [[ -z ${SOURCES[$NAME]:-} ]] || ! [[ -s ${SOURCES[$NAME]} ]]; then
    rm -f -- "$CONF"
  fi
done
