#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit
shopt -u failglob

if ! [[ -t 1 ]]; then
  exec <&3 >&3
fi

HOST="$HOSTNAME"
while read -r LINE; do
  LINE="${LINE%$'\r'}"
  if [[ -z $LINE ]]; then
    break
  fi

  LHS="${LINE%%:*}"
  KEY="${LHS,,}"
  case "$KEY" in
  host)
    HOST="${LINE##*: }"
    ;;
  *) ;;
  esac
done

tee -- <<- 'EOF'
HTTP/1.0 200 OK
Content-Type: text/plain; charset=utf-8

EOF

FQDN="$(hostname --all-fqdns | cut --delimiter ' ' --fields -1)"

for F in /var/lib/local/postgresql/*/init.user; do
  NAME="${F%/*}"
  NAME="${NAME##*/}"
  printf -- '%s\n' "$NAME"
  LINE="$(< "$F")"
  NAME="${LINE%%' : '*}"
  PASSWD="${LINE#*' : '}"
  PASS="$(jq --exit-status --raw-input --raw-output '@uri' <<< "$PASSWD")"
  PSQL1=(psql -- "postgres://$NAME:$PASS@$HOST/$NAME")
  PSQL2=(psql -- "postgres://$NAME:$PASS@$FQDN/$NAME")
  printf -- '%s\n' "postgres://$NAME:$PASSWD@$HOST/$NAME" "${PSQL1[*]@Q}" "${PSQL2[*]@Q}"
  /usr/local/libexec/hr.sh
  printf -- '\n'
done

/usr/local/libexec/hr-run.sh systemctl --no-pager status --lines 0 -- '1-postgresql@*.service' || true
