#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

: "${STATE_DIRECTORY:?}"

HOST="$1"
JOURNAL="$STATE_DIRECTORY/$HOST.journal"

CURL=(
  curl
  --fail
  --unix-socket /tmp/journal.sock
  --no-buffer
  --no-progress-meter
  --header Accept:application/vnd.fdo.journal
)

if [[ -f $JOURNAL ]]; then
  CURSOR_FILE="$(mktemp)"
  journalctl --quiet --file "$JOURNAL" --reverse --lines 0 --cursor-file "$CURSOR_FILE"
  if [[ -s $CURSOR_FILE ]]; then
    CURL+=(--header "Range:entries=$(< "$CURSOR_FILE"):1:")
  fi
fi
CURL+=(-- "http://$HOST/entries?follow")

exec -- /run/current-system/sw/lib/systemd/systemd-journal-remote --output "$JOURNAL" --getter "${CURL[*]}"
