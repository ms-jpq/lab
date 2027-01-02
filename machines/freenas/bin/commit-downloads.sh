#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

if [[ -z ${INVOCATION_ID:-} ]]; then
  UNIT="${0##*/}"
  UNIT="${UNIT%.sh}"
  SVC="$UNIT.service"
  if systemctl list-units --all --output json -- "$SVC" | jq --exit-status 'any(.sub == "start" or .sub == "running")' > /dev/null; then
    exec -- journalctl --boot --follow --unit "$SVC"
  else
    PROPERTIES=(
      --property=ProtectSystem=strict
      --property=ProtectHome=tmpfs
      --property=PrivateTmp=yes
      --property=SyslogIdentifier="$SVC"
      --property=BindReadOnlyPaths=/home/mnt/downloads
      --property=BindPaths=/home/mnt/media/_tmp_
    )
    exec -- systemd-run --service-type oneshot --no-block --unit "$UNIT" "${PROPERTIES[@]}" -- "$0" "$@"
  fi
fi

SRC="/home/mnt/${1:-downloads/done}"
DST='/home/mnt/media/_tmp_/'

RSYNC=(
  rsync
  --verbose
  --mkpath
  --recursive
  --links
  --perms
  --times
  --human-readable
  -- "$SRC/" "$DST"
)

"${RSYNC[@]}"
chown -v --recursive -- media:media "$DST"
