#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit
shopt -u failglob dotglob

OUT="${1:?}"
ROOT=/etc/local/live-reload

for CONF in "$ROOT"/*.{service,timer}; do
  if ! [[ -f $CONF ]]; then
    continue
  fi
  NAME="${CONF#"$ROOT/"}.conf"
  UNIT="$(systemd-escape --path --template 3-live-reload@.service -- "$NAME")"
  mkdir -p -- "$OUT/multi-user.target.wants" "$OUT/$UNIT.d"
  ln -v -sTnfr -- /etc/systemd/system/3-live-reload@.service "$OUT/multi-user.target.wants/$UNIT"
  ln -v -sTnfr -- "$CONF" "$OUT/$UNIT.d/0-reload.conf"

  WATCH="${UNIT%.service}.path"
  {
    printf -- '%s\n' '[Path]'
    for INPUT in "$CONF.conf" "$CONF.conf"/**; do
      INPUT="${INPUT//\\/\\\\}"
      INPUT="${INPUT//$'\n'/\\n}"
      printf -- '%s\n' "PathChanged=${INPUT//%/%%}"
    done
  } > "$OUT/$WATCH"
  ln -v -sTnfr -- "$OUT/$WATCH" "$OUT/multi-user.target.wants/$WATCH"
done
