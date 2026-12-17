#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit
shopt -u failglob

RUN="$1"
WANTS="$RUN/sockets.target.wants"

mkdir -v -p -- "$WANTS"
for BIN in /usr/local/opt/cgi/bin/* /etc/local/cgi/bin/*; do
  if [[ -x $BIN ]]; then
    NAME="$(systemd-escape -- "${BIN##*/}")"
    NAME="6-cgi-$NAME"
    SOCK="$RUN/$NAME.socket"
    SVC="$RUN/$NAME@.service"
    cp -v -f -- /usr/local/opt/cgi/6-cgi-@.service "$SVC"
    cp -v -f -- /usr/local/opt/cgi/6-cgi-.socket "$SOCK"
    mkdir -p -- "$SVC.d"
    printf -- '[Service]\nExecStart=\nExecStart="%s"\n' "$BIN" > "$SVC.d/0-command.conf"
    chmod g+r,o+r -- "$SVC" "$SOCK"
    ln -v -sTnf -- "$SOCK" "$WANTS/$NAME.socket"
  fi
done
