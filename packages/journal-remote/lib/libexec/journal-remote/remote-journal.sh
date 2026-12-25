#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

: "${STATE_DIRECTORY:?}"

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

HOST="$1"
MACHINE="${HOST#journal.}"
JOURNAL="$STATE_DIRECTORY/journal.${MACHINE%%.*}.home.arpa.journal"
TIMEOUT="$2"

CAT=(
  curl
  --fail
  --unix-socket /tmp/journal.sock
  --no-buffer
  --no-progress-meter
  --header 'Accept: application/vnd.fdo.journal'
)

if [[ -f $JOURNAL ]]; then
  F="$(mktemp)"
  journalctl --file "$JOURNAL" --reverse --lines 0 --cursor-file "$F" > /dev/null
  if [[ -s $F ]]; then
    CURSOR="$(< "$F")"
    CAT+=(--header "Range: entries=$CURSOR:1:")
  fi
fi
CAT+=(-- "http://$HOST/entries?follow")

RTAIL=(
  chronic
  --
  /run/current-system/sw/lib/systemd/systemd-journal-remote
  --output "$JOURNAL"
  -- -
)

timeout --preserve-status "$TIMEOUT" "${CAT[@]}" | "${RTAIL[@]}"
