#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

export -- DEBIAN_FRONTEND=noninteractive

if ((EUID != 0)); then
  printf -- '%s\n' 'Run this script as root.' >&2
  exit 1
fi

if [[ ${RECUR:-} == 1 ]]; then
  apt-get update --error-on=any
  apt-get full-upgrade --assume-yes -o APT::Get::Always-Include-Phased-Updates=true -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold

  if [[ -e /run/reboot-required ]]; then
    printf -- '%s\n' 'Preparatory updates require a reboot. Reboot, then rerun this script.' >&2
    exit 1
  fi
  exec -- do-release-upgrade --frontend=DistUpgradeViewNonInteractive
fi

SELF="$(realpath -- "$0")"
SESSION='version-upgrade'
TM=(tmux -L "$SESSION" -f /dev/null)
WORKER=(env RECUR=1 "$SELF")

if "${TM[@]}" has-session -t "=$SESSION" 2> /dev/null; then
  STATE="$("${TM[@]}" display-message -p -t "=$SESSION:" '#{pane_dead}:#{pane_dead_status}')"
  case "$STATE" in
  0:* | 1:0) ;;
  1:*)
    "${TM[@]}" respawn-pane -t "=$SESSION:" "${WORKER[@]}"
    ;;
  *)
    printf -- 'Unexpected tmux pane state: %s\n' "$STATE" >&2
    exit 1
    ;;
  esac
else
  printf -- '%s\n' 'Before proceeding, ensure backups and a tested recovery console exist. tmux does not protect against loss of SSH access.' >&2
  "${TM[@]}" new-session -d -s "$SESSION" /bin/sh \; set-option -w -t "=$SESSION:" remain-on-exit on \; respawn-pane -k -t "=$SESSION:" "${WORKER[@]}"
fi

exec -- env -u TMUX "${TM[@]}" attach-session -t "=$SESSION"
