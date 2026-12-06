#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

if [[ -f /.dockerenv ]] || ! systemd-notify --booted; then
  exit 0
fi

CONF="$1"
ENV="$2"
SMB_EXPORTS="$(sed -E -e 's/^SMB_EXPORTS=//' -- "$ENV")"

USERNAME="$(id --name --user -- 1000)"
# usermod --append --groups sambashare -- "$USERNAME"

readarray -t -d ',' -- ROWS <<< "$SMB_EXPORTS"
NUS=(net --configfile "$CONF" usershare)

for ROW in "${ROWS[@]}"; do
  ROW="${ROW//[[:space:]]/''}"
  if [[ -z $ROW ]]; then
    continue
  fi

  DIR="/media/$ROW"
  NAME="${ROW##*/}"
  mkdir -v -p -- "$DIR"
  STAT="$(stat --format='%U:%G' -- "$DIR")"
  UG="$USERNAME":"$USERNAME"
  if [[ $STAT != "$UG" ]]; then
    chown -v -- "$UG" "$DIR"
  fi
  runuser --user "$USERNAME" -- "${NUS[@]}" add "$NAME" "$DIR" '' 'everyone:F' 'guest_ok=y'
done

exec -- "${NUS[@]}" list --long
