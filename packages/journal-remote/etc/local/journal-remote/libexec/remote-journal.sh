#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

if [[ -z ${UNDER:-} ]]; then
  while true; do
    if UNDER=1 "$0" "$@"; then
      :
    else
      if [[ $? == 143 ]]; then
        :
      else
        exit 1
      fi
    fi
  done
fi

REMOTE="$1"
JOURNAL="$2"
TIMEOUT="$3"

CAT=(
  curl
  --fail
  --location
  --insecure
  --no-buffer
  --no-progress-meter
  --header 'Accept: application/vnd.fdo.journal'
  --config -
)

if [[ -f $JOURNAL ]]; then
  F="$(mktemp)"
  journalctl --file "$JOURNAL" --reverse --lines 0 --cursor-file "$F" > /dev/null
  if [[ -s $F ]]; then
    CURSOR="$(< "$F")"
    CAT+=(--header "Range: entries=$CURSOR:1:")
  fi
fi
CAT+=(-- "https://$REMOTE:8443/entries?follow")

RTAIL=(
  chronic
  --
  /run/current-system/sw/lib/systemd/systemd-journal-remote
  --output "$JOURNAL"
  -- -
)

PASSWD="8080:$({
  cat -- "${CREDENTIALS_DIRECTORY:?}/journal-auth.env"
  cut --delimiter '.' --field 1 <<< "$REMOTE"
} | tr --delete -- '\n' | b3sum --no-names)"
timeout --preserve-status "$TIMEOUT" "${CAT[@]}" <<< "--user $PASSWD" | "${RTAIL[@]}"
